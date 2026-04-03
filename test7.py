import librosa
import numpy as np
import pygame
import time
import serial
import os
import subprocess

# --- CONFIG ---
# FILE_PATH = "your_song.mp3"
# FILE_PATH = 'Daft Punk - Harder Better Faster Stronger (Reality Test Bootleg) [rL_RslBjXto].mp3'
FILE_PATH = 'Across the Spider-Verse (Intro) ｜ Spider-Man： Across the Spider-Verse (Original Score) [d_dEQ_V9YAg].mp3'
FILE_PATH = 'Daft Punk - Harder Better Faster Stronger (Reality Test Bootleg) [rL_RslBjXto].mp3'
FILE_PATH = 'Patapaa - One Corner feat. Ras Cann & Mr Loyalty (Official Video) [SHeQAOWwQQw].mp3'
FILE_PATH = 'Linkin Park - In The End (Mellen Gi & Tommee Profitt Remix).mp3'
# STEM_FOLDER = "separated/htdemucs/your_song"
FPS = 30  # Keep this synced with your loop
SYNC_BYTE = 0xAA
COM_PORT = "/dev/ttyUSB0" # Ensure this is correct

song_name = os.path.splitext(os.path.basename(FILE_PATH))[0]
output_dir = "separated/htdemucs"   
os.makedirs(output_dir, exist_ok=True)
stem_path = os.path.join(output_dir, song_name)
os.makedirs(stem_path, exist_ok=True)


# --- 1. SETTINGS ---
# FILE_PATH = "Adele - Hello (Official Music Video).mp3"  # Ensure the original song is here
# # STEM_FOLDER = "separated/htdemucs/Adele" # Path to your Demucs output
# FILE_PATH = 'Adele - Hello (Official Music Video).mp3'
FPS = 60
# COM_PORT = "/dev/ttyUSB0" 
BAUD_RATE = 115200
SYNC_BYTE = 0xAA

# song_name = os.path.splitext(os.path.basename(FILE_PATH))[0]
# output_dir = "separated/htdemucs"
# # os.makedirs(STEM_FOLDER, exist_ok=True)
# stem_path = os.path.join(output_dir, song_name)

# os.makedirs(stem_path, exist_ok=True)


if not os.path.exists(stem_path):
    print(f"--- AI separation starting for: {song_name} ---")
    # We use --mp3 to bypass the Windows saving bug
    subprocess.run(["demucs", "--mp3", FILE_PATH], check=True)
    print("--- Separation Complete! ---")
else:
    print(f"--- Stems found for {song_name}, skipping AI step. ---")


# --- 2. HARDWARE INIT ---
try:
    esp32 = serial.Serial(COM_PORT, BAUD_RATE, timeout=0.1)
    hardware_connected = True
    time.sleep(2)
    print("ESP32 Linked.")
except:
    hardware_connected = False
    print("Running in Simulation Mode (No ESP32 found).")

# --- 3. LOAD STEMS & PROCESS FREQUENCIES ---
print("Analyzing Stems...")
def load_spec(filename):
    path = os.path.join(stem_path, filename)
    y, sr = librosa.load(path, sr=22050)
    hop_length = int(sr / FPS)
    # Get magnitude spectrogram
    stft = np.abs(librosa.stft(y, hop_length=hop_length))
    # Convert to DB and normalize roughly between 0 and 1
    db = librosa.amplitude_to_db(stft, ref=np.max)
    return (db + 80) / 80 # Normalized 0.0 to 1.0

spec_drums  = load_spec("drums.mp3")
spec_bass   = load_spec("bass.mp3")
spec_vocals = load_spec("vocals.mp3")
spec_other  = load_spec("other.mp3")

# --- 4. RING MAPPING LOGIC ---
def get_ring_index(x, y):
    return min(x, 7-x, y, 7-y)

# --- 5. MAIN LOOP ---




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

while pygame.mixer.music.get_busy():
    # Sync frame to actual music position
    current_pos = pygame.mixer.music.get_pos() / 1000.0
    frame = int(current_pos * FPS)
    
    if frame >= specs["drums"].shape[1]: break

    # CALC INTENSITIES (Adjust sensitivity 1.0 - 5.0 to find your 'sweet spot')
    i_drums  = get_intensity(specs["drums"],  frame, (0, 15),   sensitivity=3.0)
    i_bass   = get_intensity(specs["bass"],   frame, (5, 30),   sensitivity=2.0)
    i_vocals = get_intensity(specs["vocals"], frame, (40, 120), sensitivity=1.8)
    i_other  = get_intensity(specs["other"],  frame, (20, 80),  sensitivity=1.5)

    # MAP TO RGB (Using your working logic)
    # Ring 3 (Center): Drums - White flash
    c3 = [int(255 * i_drums)] * 3 if i_drums > 0.4 else [0,0,0]
    # Ring 2: Bass - Purple/Blue
    c2 = [int(255 * i_bass), 0, int(255 * i_bass)]
    # Ring 1: Other - Cyan
    c1 = [0, int(255 * i_other), int(255 * i_other)]
    # Ring 0: Vocals - Amber
    c0 = [int(255 * i_vocals), int(150 * i_vocals), 0]

    ring_colors = [c0, c1, c2, c3]

    # BUILD PACKET
    packet = bytearray([SYNC_BYTE])
    for y in range(8):
        is_even = (y % 2 == 0)
        for x_raw in range(8):
            # Ring Logic
            dist_x = min(x_raw, 7 - x_raw)
            dist_y = min(y, 7 - y)
            ring_id = min(dist_x, dist_y)
            
            rgb = ring_colors[ring_id]
            packet.extend(rgb)
            
            # Preview
            pygame.draw.rect(screen, rgb, (x_raw*50, y*50, 48, 48))

    # SEND
    if len(packet) == 193:
        esp32.write(packet)
        esp32.flush()

    pygame.display.flip()
    time.sleep(1/FPS)

esp32.close()
pygame.quit()