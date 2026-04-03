# import librosa
# import numpy as np
# import pygame
# import time
# import serial

# # --- 1. SETTINGS & LOADING ---
# FILE_PATH = "Daft Punk - Harder Better Faster Stronger (Reality Test Bootleg) [rL_RslBjXto].mp3"
# FILE_PATH = "Patapaa - One Corner feat. Ras Cann & Mr Loyalty (Official Video) [SHeQAOWwQQw].mp3"
# FPS = 60
# SCREEN_WIDTH = 800
# SCREEN_HEIGHT = 400
# NUM_BARS = 64  
# BAR_WIDTH = SCREEN_WIDTH // NUM_BARS
# FALLOFF_SPEED = 5        
# PEAK_FALLOFF_SPEED = 2   

# # --- NEW HARDWARE SETTINGS ---
# COM_PORT = "COM4"        # <-- DOUBLE CHECK THIS IN DEVICE MANAGER
# BAUD_RATE = 115200
# BRIGHTNESS_LIMIT = 0.05   # 0.15 = 15% brightness. Lower this if it's still too bright!
# SYNC_BYTE = 0xAA

# # Initialize Hardware
# try:
#     esp32 = serial.Serial(COM_PORT, BAUD_RATE, timeout=0.1)
#     hardware_connected = True
#     print(f"Connected to ESP32 on {COM_PORT}")
# except Exception as e:
#     hardware_connected = False
#     print(f"Hardware not connected: {e}")

# # Initialize arrays for smoothing
# prev_heights = np.zeros(NUM_BARS)
# peak_heights = np.zeros(NUM_BARS)

# print("Analyzing song... please wait.")
# y, sr = librosa.load(FILE_PATH)
# hop_length = int(sr / FPS)
# stft = np.abs(librosa.stft(y, hop_length=hop_length, n_fft=2048))
# spectrogram_db = librosa.amplitude_to_db(stft, ref=np.max)

# # --- 2. THE LIGHT SHOW ---
# pygame.init()
# screen = pygame.display.set_mode((SCREEN_WIDTH, SCREEN_HEIGHT))
# pygame.display.set_caption("Spectrogram Light Show - Hardware Integrated")

# pygame.mixer.music.load(FILE_PATH)
# pygame.mixer.music.play()

# start_time = time.time()
# running = True

# while running:
#     for event in pygame.event.get():
#         if event.type == pygame.QUIT:
#             running = False

#     elapsed_time = time.time() - start_time
#     current_frame = int(elapsed_time * FPS)
    
#     if current_frame >= spectrogram_db.shape[1]:
#         break
        
#     current_data = spectrogram_db[:, current_frame]
#     screen.fill((5, 5, 10)) 

#     # Start building the packet for the ESP32
#     if hardware_connected:
#         packet = bytearray([SYNC_BYTE])

#     for i in range(NUM_BARS):
#         # Logarithmic scaling for frequency bins (better visual spacing)
#         idx = int((i / NUM_BARS)**1.5 * (spectrogram_db.shape[0] * 0.5))
#         raw_val = current_data[idx] + 80 
        
#         target_height = int(np.clip(raw_val * (SCREEN_HEIGHT / 60), 0, SCREEN_HEIGHT))
        
#         # Smoothing Logic
#         if target_height > prev_heights[i]:
#             prev_heights[i] = target_height
#         else:
#             prev_heights[i] = max(0, prev_heights[i] - FALLOFF_SPEED)
            
#         # Peak Marker Logic
#         if prev_heights[i] > peak_heights[i]:
#             peak_heights[i] = prev_heights[i]
#         else:
#             peak_heights[i] = max(0, peak_heights[i] - PEAK_FALLOFF_SPEED)

#         # Pygame Rendering
#         h = prev_heights[i]
#         x_pos = i * BAR_WIDTH
#         y_pos = (SCREEN_HEIGHT - h) // 2
        
#         color = pygame.Color(0)
#         color.hsva = (i / NUM_BARS * 280, 90, 100, 100) 
        
#         pygame.draw.rect(screen, color, (x_pos + 1, y_pos, BAR_WIDTH - 2, h), border_radius=4)
        
#         peak_y = (SCREEN_HEIGHT - peak_heights[i]) // 2
#         pygame.draw.line(screen, (255, 255, 255), (x_pos + 2, peak_y), (x_pos + BAR_WIDTH - 3, peak_y), 2)

#         # --- HARDWARE PIXEL CALCULATION ---
#         if hardware_connected:
#             # Scale brightness by the bar height (intensity) and our master limit
#             intensity = h / SCREEN_HEIGHT
            
#             r = int(color.r * intensity * BRIGHTNESS_LIMIT)
#             g = int(color.g * intensity * BRIGHTNESS_LIMIT)
#             b = int(color.b * intensity * BRIGHTNESS_LIMIT)
            
#             packet.extend([r, g, b])

#     # Send the finished frame to the ESP32
#     if hardware_connected:
#         esp32.write(packet)

#     pygame.display.flip()
    
# pygame.quit()

# if hardware_connected:
#     esp32.close()




# ------------Design Nubmber 2 ---------


# import librosa
# import numpy as np
# import pygame
# import time
# import serial

# # --- 1. SETTINGS ---
# FILE_PATH = "Daft Punk - Harder Better Faster Stronger (Reality Test Bootleg) [rL_RslBjXto].mp3"
# FPS = 60
# MATRIX_SIZE = 8
# BRIGHTNESS_LIMIT = 0.12
# COM_PORT = "COM4" # Change to your actual COM port
# SYNC_BYTE = 0xAA

# # Store the history of the 8x8 grid (8 rows of 8 pixels)
# # We initialize it with zeros (black)
# history_grid = np.zeros((MATRIX_SIZE, MATRIX_SIZE, 3), dtype=int)

# # --- HARDWARE INIT ---
# try:
#     esp32 = serial.Serial(COM_PORT, 115200, timeout=0.1)
#     hardware_connected = True
#     print(f"Connected to ESP32 on {COM_PORT}")
# except:
#     hardware_connected = False
#     print("Hardware not found. Running screen-only.")

# # --- AUDIO ANALYSIS ---
# print("Analyzing song...")
# y, sr = librosa.load(FILE_PATH)
# hop_length = int(sr / FPS)
# stft = np.abs(librosa.stft(y, hop_length=hop_length, n_fft=2048))
# spectrogram_db = librosa.amplitude_to_db(stft, ref=np.max)

# pygame.init()
# screen = pygame.display.set_mode((400, 400))
# pygame.mixer.music.load(FILE_PATH)
# pygame.mixer.music.play()

# start_time = time.time()
# running = True

# while running:
#     for event in pygame.event.get():
#         if event.type == pygame.QUIT: running = False

#     elapsed_time = time.time() - start_time
#     current_frame = int(elapsed_time * FPS)
    
#     if current_frame >= spectrogram_db.shape[1]: break
        
#     current_data = spectrogram_db[:, current_frame]
#     screen.fill((0, 0, 0))

#     # --- WATERFALL SHIFT ---
#     # Move every row down by one (Row 6 becomes Row 7, etc.)
#     for y_move in range(MATRIX_SIZE - 1, 0, -1):
#         history_grid[y_move] = history_grid[y_move - 1]

#     # --- CALCULATE NEW TOP ROW (ROW 0) ---
#     for x_pix in range(MATRIX_SIZE):
#         # Map 8 frequency zones across the 8 horizontal pixels
#         # Bass on the left (0), Treble on the right (7)
#         start_bin = int((x_pix / MATRIX_SIZE)**2 * 200)
#         end_bin = int(((x_pix + 1) / MATRIX_SIZE)**2 * 200) + 1
        
#         val = np.mean(current_data[start_bin:end_bin]) + 80
#         intensity = np.clip(val / 60, 0, 1) * BRIGHTNESS_LIMIT
        
#         # Color: Red for Bass -> Blue for Highs
#         color = pygame.Color(0)
#         color.hsva = (x_pix / MATRIX_SIZE * 280, 90, 100, 100)
        
#         r, g, b = int(color.r * intensity), int(color.g * intensity), int(color.b * intensity)
#         history_grid[0][x_pix] = [r, g, b]

#     # --- SEND TO HARDWARE & DRAW ---
#     if hardware_connected:
#         packet = bytearray([SYNC_BYTE])

#     for y_pix in range(MATRIX_SIZE):
#         for x_pix in range(MATRIX_SIZE):
#             r, g, b = history_grid[y_pix][x_pix]
            
#             # Snake/Zig-Zag Wiring Correction
#             # If your matrix is wired in a snake pattern, flip every other row
#             draw_x = (MATRIX_SIZE - 1 - x_pix) if (y_pix % 2 == 1) else x_pix
            
#             if hardware_connected:
#                 # We append pixels in the order the ESP32 expects them
#                 # Note: We use the 'draw_x' logic here for the hardware order
#                 # If the image looks mirrored on hardware, remove the 'draw_x' part
#                 pixel_r, pixel_g, pixel_b = history_grid[y_pix][draw_x]
#                 packet.extend([pixel_r, pixel_g, pixel_b])

#             # Draw to Pygame Screen
#             pygame.draw.rect(screen, (r*5, g*5, b*5), (x_pix*50, y_pix*50, 48, 48))

#     if hardware_connected:
#         esp32.write(packet)

#     pygame.display.flip()

# pygame.quit()


# ------------Design Nubmber 3 ---------


# import librosa
# import numpy as np
# import pygame
# import time
# import serial

# # --- 1. SETTINGS ---
# FILE_PATH = "Daft Punk - Harder Better Faster Stronger (Reality Test Bootleg) [rL_RslBjXto].mp3"
# FPS = 60
# MATRIX_SIZE = 8
# BRIGHTNESS_LIMIT = 0.15 
# COM_PORT = "COM4" 
# SYNC_BYTE = 0xAA

# # --- HARDWARE INIT ---
# try:
#     esp32 = serial.Serial(COM_PORT, 115200, timeout=0.1)
#     hardware_connected = True
#     print(f"Connected to ESP32 on {COM_PORT}")
# except:
#     hardware_connected = False
#     print("Hardware not found. Running screen-only.")

# # --- AUDIO ANALYSIS ---
# y, sr = librosa.load(FILE_PATH)
# hop_length = int(sr / FPS)
# stft = np.abs(librosa.stft(y, hop_length=hop_length, n_fft=2048))
# spectrogram_db = librosa.amplitude_to_db(stft, ref=np.max)

# pygame.init()
# screen = pygame.display.set_mode((400, 400))
# pygame.mixer.music.load(FILE_PATH)
# pygame.mixer.music.play()

# start_time = time.time()
# running = True

# # We'll create a 2D array to hold our 8x8 color data
# grid_colors = np.zeros((8, 8, 3), dtype=int)

# while running:
#     for event in pygame.event.get():
#         if event.type == pygame.QUIT: running = False

#     elapsed_time = time.time() - start_time
#     current_frame = int(elapsed_time * FPS)
    
#     if current_frame >= spectrogram_db.shape[1]: break
        
#     current_data = spectrogram_db[:, current_frame]
#     screen.fill((0, 0, 0))

#     # --- BUTTERFLY CALCULATIONS ---
#     # We only loop through a 4x4 quadrant
#     for y_half in range(4):
#         for x_half in range(4):
#             # Map frequencies to this 4x4 area
#             # Bass is in the center (x=3, y=3), Highs towards the corners
#             dist_from_inner_corner = np.sqrt((3-x_half)**2 + (3-y_half)**2)
            
#             # Pick a frequency bin based on distance
#             bin_idx = int(np.clip(dist_from_inner_corner * 40, 0, 400))
#             val = current_data[bin_idx] + 80
#             intensity = np.clip(val / 65, 0, 1) * BRIGHTNESS_LIMIT
            
#             # Color: Shift hue based on time + position for extra "vibrancy"
#             hue = (elapsed_time * 0.1 + dist_from_inner_corner * 0.1) % 1.0
#             color = pygame.Color(0)
#             color.hsva = (hue * 360, 90, 100, 100)
            
#             r, g, b = int(color.r * intensity), int(color.g * intensity), int(color.b * intensity)

#             # --- MIRRORING LOGIC ---
#             # Top-Left (Original)
#             grid_colors[y_half][x_half] = [r, g, b]
#             # Top-Right (Horizontal Flip)
#             grid_colors[y_half][7 - x_half] = [r, g, b]
#             # Bottom-Left (Vertical Flip)
#             grid_colors[7 - y_half][x_half] = [r, g, b]
#             # Bottom-Right (Both Flips)
#             grid_colors[7 - y_half][7 - x_half] = [r, g, b]

#     # --- SEND TO HARDWARE ---
#     if hardware_connected:
#         packet = bytearray([SYNC_BYTE])
#         for y_pix in range(8):
#             # Snake wiring check
#             is_even_row = (y_pix % 2 == 0)
#             for x_pix in range(8):
#                 # If snake wiring, flip the x-order for odd rows
#                 target_x = x_pix if is_even_row else (7 - x_pix)
#                 pr, pg, pb = grid_colors[y_pix][target_x]
#                 packet.extend([pr, pg, pb])
#         esp32.write(packet)

#     # --- DRAW PREVIEW ---
#     for y_draw in range(8):
#         for x_draw in range(8):
#             r, g, b = grid_colors[y_draw][x_draw]
#             pygame.draw.rect(screen, (r*5, g*5, b*5), (x_draw*50, y_draw*50, 48, 48))

#     pygame.display.flip()

# pygame.quit()

import librosa
import numpy as np
import pygame
import time
import serial
import os
import subprocess

# --- 1. SETTINGS ---
# FILE_PATH = "Daft Punk - Harder Better Faster Stronger (Reality Test Bootleg) [rL_RslBjXto].mp3" 
# FILE_PATH = "Superstition [ftdZ363R9kQ].mp3"
# FILE_PATH = "Adele - Hello (Official Music Video).mp3"
FILE_PATH = "Across the Spider-Verse (Intro) ｜ Spider-Man： Across the Spider-Verse (Original Score) [d_dEQ_V9YAg].mp3"
FPS = 60
BRIGHTNESS_LIMIT = 0.05 
COM_PORT = "/dev/ttyUSB0" 
SYNC_BYTE = 0xAA
BAUD_RATE = 115200

# --- 2. AUTOMATIC AI SEPARATION (PRE-PROCESS) ---
song_name = os.path.splitext(os.path.basename(FILE_PATH))[0]
output_dir = "separated/htdemucs"
stem_path = os.path.join(output_dir, song_name)

if not os.path.exists(stem_path):
    print(f"--- AI separation starting for: {song_name} ---")
    # We use --mp3 to bypass the Windows saving bug
    subprocess.run(["demucs", "--mp3", FILE_PATH], check=True)
    print("--- Separation Complete! ---")
else:
    print(f"--- Stems found for {song_name}, skipping AI step. ---")

# --- 3. HARDWARE INITIALIZATION (POST-PROCESS) ---
# We open the port here so the ESP32 doesn't time out during AI work
try:
    esp32 = serial.Serial(COM_PORT, BAUD_RATE, timeout=0.1)
    hardware_connected = True
    print(f"Hardware Link Established on {COM_PORT}")
    # Give the ESP32 a moment to wake up
    time.sleep(2)
except Exception as e:
    hardware_connected = False
    print(f"Hardware Mode Disabled: {e}")

# --- 4. LOAD AI STEMS ---
print("Loading Stems into Memory...")
def load_spec(filename):
    path = os.path.join(stem_path, filename)
    y, sr = librosa.load(path, sr=22050)
    hop_length = int(sr / FPS)
    stft = np.abs(librosa.stft(y, hop_length=hop_length))
    return librosa.amplitude_to_db(stft, ref=np.max)

spec_drums  = load_spec("drums.mp3")
spec_bass   = load_spec("bass.mp3")
spec_vocals = load_spec("vocals.mp3")
spec_other  = load_spec("other.mp3")

# --- 5. THE LIGHT SHOW ---
pygame.init()
screen = pygame.display.set_mode((400, 400))
pygame.display.set_caption(f"AI Visualizer: {song_name}")

pygame.mixer.music.load(FILE_PATH)
pygame.mixer.music.play()

start_time = time.time()
grid_colors = np.zeros((8, 8, 3), dtype=int)
running = True

while running:
    for event in pygame.event.get():
        if event.type == pygame.QUIT: running = False

    elapsed_time = time.time() - start_time
    current_frame = int(elapsed_time * FPS)
    
    if current_frame >= spec_drums.shape[1]: break
        
    screen.fill((0, 0, 0))

    # --- AI BUTTERFLY MAPPING ---
    for y in range(4):
        for x in range(4):
            # Distance from center (3.5, 3.5)
            dist = np.sqrt((3.5-(x+0.5))**2 + (3.5-(y+0.5))**2)
            
            if dist < 1.5: # CENTER: DRUMS
                val = np.mean(spec_drums[:20, current_frame]) + 80
                hue = 0.6  # Cyan/Blue
            elif dist < 3.0: # MIDDLE: BASS & OTHER
                val = (np.mean(spec_bass[:40, current_frame]) + np.mean(spec_other[20:60, current_frame])) / 2 + 80
                hue = 0.8  # Magenta
            else: # EDGES: VOCALS
                val = np.mean(spec_vocals[40:150, current_frame]) + 80
                hue = 0.12 # Amber/Gold

            intensity = max(0.3, val)  # ensures visible minimum
            # intensity = np.clip(val / 65, 0, 1) * BRIGHTNESS_LIMIT
            hue_shift = (time.time() * 50) % 360
       
            dynamic_hue = (hue * 360 + hue_shift) % 360

            color = pygame.Color(0)
            color.hsva = (dynamic_hue, 100, 100, 100)
            # color = pygame.Color(0)
            # color.hsva = (hue * 360, 95, 100, 100)
            
            r, g, b = int(color.r * intensity), int(color.g * intensity), int(color.b * intensity)

            # Mirror to 4 quadrants
            for py, px in [(y,x), (y,7-x), (7-y,x), (7-y,7-x)]:
                grid_colors[py][px] = [r, g, b]

    # --- 6. BULLETPROOF HARDWARE SEND ---
    if hardware_connected:
        packet = bytearray([SYNC_BYTE])
        
        for y_pix in range(8):
            is_even = (y_pix % 2 == 0)
            for x_pix in range(8):
                # Snake/Zig-Zag logic
                target_x = x_pix if is_even else (7 - x_pix)
                rgb = grid_colors[y_pix][target_x]
                packet.extend([int(rgb[0]), int(rgb[1]), int(rgb[2])])

        # Validate packet length before sending
        if len(packet) == 193:
            print("Sending packet...", len(packet))
            esp32.write(packet)
            # No sleep needed here; the FPS loop provides enough timing
        else:
            print(f"Skipping frame: Packet size {len(packet)} is invalid.")

    # --- 7. PREVIEW RENDERING ---
    for y_p in range(8):
        for x_p in range(8):
            # Scale preview colors for visibility on screen
            draw_color = [min(255, c*6) for c in grid_colors[y_p][x_p]]
            pygame.draw.rect(screen, draw_color, (x_p*50, y_p*50, 48, 48))
    
    pygame.display.flip()

pygame.quit()
if hardware_connected:
    esp32.close()   