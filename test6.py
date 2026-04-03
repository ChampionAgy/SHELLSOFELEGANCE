import librosa
import numpy as np
import pygame
import time
import serial
import os
import random

# --- CONFIG ---
# FILE_PATH = "your_song.mp3"
# FILE_PATH = 'Daft Punk - Harder Better Faster Stronger (Reality Test Bootleg) [rL_RslBjXto].mp3'
FILE_PATH = 'Across the Spider-Verse (Intro) ｜ Spider-Man： Across the Spider-Verse (Original Score) [d_dEQ_V9YAg].mp3'
# STEM_FOLDER = "separated/htdemucs/your_song"
FPS = 30  # Keep this synced with your loop
SYNC_BYTE = 0xAA
COM_PORT = "/dev/ttyUSB0" # Ensure this is correct


song_name = os.path.splitext(os.path.basename(FILE_PATH))[0]
output_dir = "separated/htdemucs"
stem_path = os.path.join(output_dir, song_name)
os.makedirs(stem_path, exist_ok=True)
os.makedirs(output_dir, exist_ok=True)


# --- 1. LOAD DATA ---
def load_spec(filename):
    path = os.path.join(stem_path, filename)
    y, sr = librosa.load(path, sr=22050)
    hop_length = int(sr / FPS)
    stft = np.abs(librosa.stft(y, hop_length=hop_length))
    db = librosa.amplitude_to_db(stft, ref=np.max)
    # Normalize to 0.0 - 1.0 range
    return (db + 80) / 80

print("Processing Stems...")
specs = {
    "drums":  load_spec("drums.mp3"),
    "bass":   load_spec("bass.mp3"),
    "vocals": load_spec("vocals.mp3"),
    "other":  load_spec("other.mp3")
}

# --- 2. THE SYNC LOGIC ---
def get_intensity(spec, frame, freq_range, sensitivity=1.5):
    """Extracts energy from a specific frequency range and boosts it."""
    # Freq_range is a tuple like (0, 20) for low-end
    low, high = freq_range
    data = spec[low:high, frame]
    avg = np.mean(data)
    
    # Square the value to create more 'contrast' between quiet and loud
    # Then multiply by sensitivity to hit the 0-255 range better
    boosted = np.power(avg, 2) * sensitivity
    return np.clip(boosted, 0, 1)

# --- 3. MAIN LOOP ---
pygame.init()
pygame.mixer.music.load(FILE_PATH)
esp32 = serial.Serial(COM_PORT, 115200, timeout=0.1)
screen = pygame.display.set_mode((400, 400))

pygame.mixer.music.play()
start_time = time.time()

ring_hues = [random.random() for _ in range(4)] 

while pygame.mixer.music.get_busy():
    current_pos = pygame.mixer.music.get_pos() / 1000.0
    frame = int(current_pos * FPS)
    
    if frame >= specs["drums"].shape[1]: break

    # 1. GET MUSIC INTENSITY
    # Added a bit of 'random noise' to the sensitivity so it feels more organic
    i_drums  = get_intensity(specs["drums"],  frame, (0, 15),   sensitivity=3.0 + random.uniform(-0.5, 0.5))
    i_bass   = get_intensity(specs["bass"],   frame, (5, 30),   sensitivity=2.0 + random.uniform(-0.3, 0.3))
    i_vocals = get_intensity(specs["vocals"], frame, (40, 120), sensitivity=1.8)
    i_other  = get_intensity(specs["other"],  frame, (20, 80),  sensitivity=1.5)

    intensities = [i_vocals, i_other, i_bass, i_drums]

    # 2. UPDATE RANDOM HUES (Color Drift)
    # Every frame, the color shifts slightly so the rings 'cycle' through colors
    for i in range(4):
        ring_hues[i] += random.uniform(0.001, 0.005) # Slowly drift the hue
        if ring_hues[i] > 1.0: ring_hues[i] = 0

    # 3. CONVERT HUE + INTENSITY TO RGB
    ring_colors = []
    for i in range(4):
        # Create a Pygame Color from HSVA
        # Hue: 0-360, Saturation: 100, Value: Intensity*100
        color = pygame.Color(0)
        hue_deg = (ring_hues[i] * 360) % 360
        
        # Add 'Sparkle' randomness: 5% chance to flash white on a beat
        if intensities[i] > 0.8 and random.random() > 0.95:
            ring_colors.append((255, 255, 255))
        else:
            color.hsva = (hue_deg, 100, intensities[i] * 100, 100)
            ring_colors.append((color.r, color.g, color.b))

    # --- BUILD & SEND PACKET (Same as your working logic) ---
    packet = bytearray([SYNC_BYTE])
    for y in range(8):
        for x_raw in range(8):
            ring_id = min(x_raw, 7 - x_raw, y, 7 - y)
            rgb = ring_colors[ring_id]
            packet.extend(rgb)
            pygame.draw.rect(screen, rgb, (x_raw*50, y*50, 48, 48))

    if len(packet) == 193:
        esp32.write(packet)
    
    pygame.display.flip()