import librosa
import numpy as np
import pygame
import time
import serial
import os
import subprocess


# --- 1. SETTINGS ---
# FILE_PATH = "Adele - Hello (Official Music Video).mp3"  # Ensure the original song is here
FILE_PATH = "Across the Spider-Verse (Intro) ｜ Spider-Man： Across the Spider-Verse (Original Score) [d_dEQ_V9YAg].mp3"
# STEM_FOLDER = "separated/htdemucs/Adele" # Path to your Demucs output
FPS = 30
COM_PORT = "/dev/ttyUSB0" 
BAUD_RATE = 115200
SYNC_BYTE = 0xAA

GAIN = 5.5


# --- 2. AUTOMATIC AI SEPARATION (PRE-PROCESS) ---
song_name = os.path.splitext(os.path.basename(FILE_PATH))[0]
output_dir = "separated/htdemucs"
stem_path = os.path.join(output_dir, song_name)
os.makedirs(stem_path, exist_ok=True)
os.makedirs(output_dir, exist_ok=True)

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
# pygame.init()
# screen = pygame.display.set_mode((400, 400))
# pygame.mixer.music.load(FILE_PATH)
# pygame.mixer.music.play()

# start_time = time.time()
# running = True

# --- ADD THIS SENSITIVITY TWEAK ---
def get_dynamic_intensity(spec_data, frame, freq_min, freq_max, power=2.0):
    # 1. Grab the slice of frequencies
    chunk = spec_data[freq_min:freq_max, frame]
    
    # 2. Get the average energy
    raw_val = np.mean(chunk)
    
    # 3. Apply "Power" to create contrast. 
    # Squaring the value (0.5 * 0.5 = 0.25) makes quiet parts 
    # MUCH quieter and loud parts stay bright.
    val = np.power(raw_val, power)
    
    # 4. Scale and Clamp
    return np.clip(val * 4.0, 0, 1)

pygame.init()
screen = pygame.display.set_mode((400, 400))
pygame.display.set_caption(f"AI Visualizer: {song_name}")

pygame.mixer.music.load(FILE_PATH)
pygame.mixer.music.play()

start_time = time.time()
grid_colors = np.zeros((8, 8, 3), dtype=int)
running = True

current_pos_ms = pygame.mixer.music.get_pos()
frame = int((current_pos_ms / 1000.0) * FPS)

while running:
    for event in pygame.event.get():
        if event.type == pygame.QUIT: running = False

    # Sync audio time with spectrogram frame
    elapsed = time.time() - start_time
    frame = int(elapsed * FPS)
    
    if frame >= spec_drums.shape[1]: break

    # Drums: Look at the very low frequencies (0-20) for the kick drum
    d_raw = np.mean(spec_drums[:20, frame]) * GAIN
    # Bass: Look at 20-50Hz
    b_raw = np.mean(spec_bass[5:40, frame]) * GAIN
    # Vocals: Look at the mid-range where the human voice lives
    v_raw = np.mean(spec_vocals[40:150, frame]) * GAIN
    # Other: Catch the synths/guitars
    o_raw = np.mean(spec_other[20:100, frame]) * GAIN
        
    # CALCULATE INTENSITIES FOR EACH RING
    # We take the mean of the low-to-mid frequencies for each stem
    # Ring 3 (Center): Drums (Kick/Snare energy)
    # d_intensity = np.mean(spec_drums[:30, frame]) 
    # # Ring 2: Bass (Low frequencies)
    # b_intensity = np.mean(spec_bass[:20, frame])
    # # Ring 1: Other (Mid frequencies/Synths)
    # o_intensity = np.mean(spec_other[20:80, frame])
    # # Ring 0 (Outer): Vocals (High-mid frequencies)
    # v_intensity = np.mean(spec_vocals[40:120, frame])

    # --- INSIDE YOUR WHILE LOOP ---
    d_intensity = get_dynamic_intensity(spec_drums, frame, 0, 20, power=3.0)  # High power for "Punchy" drums
    b_intensity = get_dynamic_intensity(spec_bass, frame, 0, 40, power=2.0)
    v_intensity = get_dynamic_intensity(spec_vocals, frame, 40, 150, power=1.5)
    o_intensity = get_dynamic_intensity(spec_other, frame, 30, 100, power=1.5)



    # 2. Normalize and "Clamp" (Ensure values are between 0.0 and 1.0)
    # d_intensity = np.clip(d_raw, 0, 1)
    # b_intensity = np.clip(b_raw, 0, 1)
    # v_intensity = np.clip(v_raw, 0, 1)
    # o_intensity = np.clip(o_raw, 0, 1)

    # 3. Apply to Ring Colors
    # Ring 3 (Center) - High sensitivity Drum Flash
    # c3 = [int(255 * d_intensity)] * 3 if d_intensity > 0.5 else [0,0,0]
    
    # # Ring 2 (Bass) - Deep Blue/Purple
    # c2 = [int(255 * b_intensity), 0, int(255 * b_intensity)]
    
    # # Ring 1 (Other) - Cyan
    # c1 = [0, int(255 * o_intensity), int(255 * o_intensity)]
    
    # # Ring 0 (Outer) - Amber/Gold for Vocals
    # c0 = [int(255 * v_intensity), int(120 * v_intensity), 0]

    # ring_colors = [c0, c1, c2, c3]

    # Increase the intensity by 2x or 3x to make it "pop"
    # d_intensity = np.clip(np.mean(spec_drums[:30, frame]) * 2.5, 0, 1)
    # v_intensity = np.clip(np.mean(spec_vocals[40:120, frame]) * 2.5, 0, 1)

    # MAP INTENSITY TO COLORS
    # (R, G, B) based on stem intensity
    # Center (Drums): White Flashes
    c3 = [int(255 * d_intensity)] * 3 if d_intensity > 0.7 else [0,0,0]
    # Ring 2 (Bass): Deep Blue/Purple
    c2 = [int(255 * b_intensity), 0, int(255 * b_intensity)]
    # Ring 1 (Other): Cyan/Green
    c1 = [0, int(255 * o_intensity), int(255 * o_intensity)]
    # Ring 0 (Vocals): Warm Amber/Gold
    c0 = [int(255 * v_intensity), int(150 * v_intensity), 0]

    ring_colors = [c0, c1, c2, c3]
    # ring_colors = [(120, 0, 0), (0, 120, 0), (0, 0, 120), (120, 120, 25)]

    # PREPARE BINARY PACKET
    packet = bytearray([SYNC_BYTE])
    screen.fill((0, 0, 0))

    for y in range(8):
        # Zig-Zag / Snake Logic for hardware
        is_even = (y % 2 == 0)
        for x_raw in range(8):
            x = x_raw if is_even else (7 - x_raw)
            
            # Determine ring and color
            ring_id = get_ring_index(x_raw, y) # logical x for ring calc
            rgb = ring_colors[ring_id]
            
            packet.append(max(0, min(255, rgb[0])))
            packet.append(max(0, min(255, rgb[1])))
            packet.append(max(0, min(255, rgb[2])))

            # Draw preview
            pygame.draw.rect(screen, rgb, (x_raw*10, y*10, 48, 48))

    # SEND TO ESP32
    if len(packet) == 193:
        print("packet: ", packet)
        esp32.write(packet)

    pygame.display.flip()

pygame.mixer.music.stop()
pygame.quit()
if hardware_connected: esp32.close()