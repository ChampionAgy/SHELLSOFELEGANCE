import librosa
import numpy as np
import pygame
import time
import serial
import os
import subprocess

# --- SETTINGS ---
FILE_PATH = "Across the Spider-Verse (Intro) ｜ Spider-Man： Across the Spider-Verse (Original Score) [d_dEQ_V9YAg].mp3"
FPS = 60
COM_PORT = "/dev/ttyUSB0"
BAUD_RATE = 115200

# --- 1. HARDWARE INIT ---
try:
    esp32 = serial.Serial(COM_PORT, BAUD_RATE, timeout=0.1)
    hardware_connected = True
    print(f"Hardware Link Established on {COM_PORT}")
    time.sleep(2)
except Exception as e:
    hardware_connected = False
    print(f"Hardware Mode Disabled: {e}")

# --- 2. LOAD AUDIO & COMPUTE SPECTROGRAM ---
y, sr = librosa.load(FILE_PATH, sr=22050)
hop_length = int(sr / FPS)
stft = np.abs(librosa.stft(y, hop_length=hop_length))
db_spec = librosa.amplitude_to_db(stft, ref=np.max)

# --- 3. PYGAME VISUALIZER ---
pygame.init()
screen = pygame.display.set_mode((400, 400))
pygame.display.set_caption("AI Audio LED Visualizer")
pygame.mixer.music.load(FILE_PATH)
pygame.mixer.music.play()

start_time = time.time()
running = True

def hsv_to_rgb(h, s, v):
    """Convert HSV (0-360,0-1,0-1) to 0-255 RGB"""
    h_i = int(h / 60) % 6
    f = (h / 60) - int(h / 60)
    p = v * (1 - s)
    q = v * (1 - f * s)
    t = v * (1 - (1 - f) * s)
    if h_i == 0: r, g, b = v, t, p
    elif h_i == 1: r, g, b = q, v, p
    elif h_i == 2: r, g, b = p, v, t
    elif h_i == 3: r, g, b = p, q, v
    elif h_i == 4: r, g, b = t, p, v
    else: r, g, b = v, p, q
    return int(r*255), int(g*255), int(b*255)

while running:
    for event in pygame.event.get():
        if event.type == pygame.QUIT: running = False

    elapsed_time = time.time() - start_time
    frame_idx = int(elapsed_time * FPS)
    if frame_idx >= db_spec.shape[1]: break

    # --- Simple pitch/frequency mapping ---
    bass = np.mean(db_spec[0:40, frame_idx])
    mid  = np.mean(db_spec[40:120, frame_idx])
    high = np.mean(db_spec[120:256, frame_idx])

    # Map -80..0 dB → 0..1 intensity
    bass = np.interp(bass, [-80, 0], [0, 1])
    mid  = np.interp(mid,  [-80, 0], [0, 1])
    high = np.interp(high, [-80, 0], [0, 1])

    # --- HSV color based on pitch ---
    hue = (time.time() * 50) % 360           # rainbow rotation
    sat = 1.0
    val = 0.3 + 0.7 * (bass + mid + high)/3  # brightness = average intensity

    r, g, b = hsv_to_rgb(hue, sat, val)

    # --- SEND TO ESP32 ---
    if hardware_connected:
        esp32.write(bytearray([r, g, b]))

    # --- PYGAME PREVIEW ---
    screen.fill((r, g, b))
    pygame.display.flip()
    time.sleep(1 / FPS)

pygame.quit()
if hardware_connected:
    esp32.close()