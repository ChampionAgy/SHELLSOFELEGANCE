import librosa
import numpy as np
import pygame
import time
import serial
import os

# --- 1. SETTINGS ---
FILE_PATH = "Adele - Hello (Official Music Video).mp3"  # Ensure the original song is here
# STEM_FOLDER = "separated/htdemucs/Adele" # Path to your Demucs output
FILE_PATH = 'Linkin Park - In The End (Mellen Gi & Tommee Profitt Remix).mp3'
FPS = 60
COM_PORT = "/dev/ttyUSB0" 
BAUD_RATE = 115200
SYNC_BYTE = 0xAA

song_name = os.path.splitext(os.path.basename(FILE_PATH))[0]
output_dir = "separated/htdemucs"
# os.makedirs(STEM_FOLDER, exist_ok=True)
stem_path = os.path.join(output_dir, song_name)

os.makedirs(stem_path, exist_ok=True)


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
pygame.init()
screen = pygame.display.set_mode((400, 400))
pygame.mixer.music.load(FILE_PATH)
pygame.mixer.music.play()

start_time = time.time()
running = True

while running:
    for event in pygame.event.get():
        if event.type == pygame.QUIT: running = False

    # Sync audio time with spectrogram frame
    elapsed = time.time() - start_time
    frame = int(elapsed * FPS)
    
    if frame >= spec_drums.shape[1]: break
        
    # CALCULATE INTENSITIES FOR EACH RING
    # We take the mean of the low-to-mid frequencies for each stem
    # Ring 3 (Center): Drums (Kick/Snare energy)
    d_intensity = np.mean(spec_drums[:30, frame]) 
    # Ring 2: Bass (Low frequencies)
    b_intensity = np.mean(spec_bass[:20, frame])
    # Ring 1: Other (Mid frequencies/Synths)
    o_intensity = np.mean(spec_other[20:80, frame])
    # Ring 0 (Outer): Vocals (High-mid frequencies)
    v_intensity = np.mean(spec_vocals[40:120, frame])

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
            pygame.draw.rect(screen, rgb, (x_raw*20, y*20, 48, 48))

    # SEND TO ESP32
    if hardware_connected and len(packet) == 193:
        esp32.write(packet)

    pygame.display.flip()

pygame.mixer.music.stop()
pygame.quit()
if hardware_connected: esp32.close()