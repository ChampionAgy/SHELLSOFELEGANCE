import pygame
import serial
import time

# --- CONFIGURATION ---
PORT = '/dev/ttyUSB0'        # Change to your port
BAUD = 115200
SYNC_BYTE = 0xAA     # Must match ESP32
SIZE = 8             # 8x8 Matrix
PIXEL_SIZE = 50      # Size of each square in the Pygame window
FPS = 30             # Frames per second
frame = 0
def get_ring_index(x, y):
    dist_x = min(x, (SIZE - 1) - x)
    dist_y = min(y, (SIZE - 1) - y)
    return min(dist_x, dist_y)

# --- INITIALIZE HARDWARE & UI ---
try:
    ser = serial.Serial(PORT, BAUD, timeout=0.1)
    time.sleep(2)
    hardware_connected = True
    print("Connected to ESP32.")
except:
    hardware_connected = False
    print("Hardware not found. Running in simulation mode.")

pygame.init()
screen = pygame.display.set_caption("Pygame to ESP32 Bridge")
window = pygame.display.set_mode((SIZE * PIXEL_SIZE, SIZE * PIXEL_SIZE))
clock = pygame.time.Clock()

running = True
while running:
    # 1. Handle Events
    if frame % 30 == 0: # Every 30 frames
        print(f"Frame {frame}: Sending 193 bytes to {PORT}")
    for event in pygame.event.get():
        if event.type == pygame.QUIT:
            running = False

    # 2. Generate Colors (Example: Randomizing ring colors every few frames)
    # In a real app, these would come from your music analysis
    ring_colors = [
        pygame.Color(0), pygame.Color(0), pygame.Color(0), pygame.Color(0)
    ]
    for i in range(4):
        ring_colors[i].hsva = ((time.time() * 50 + i * 30) % 360, 100, 100, 100)

    # 3. DRAW TO PYGAME & PREPARE BINARY PACKET
    # Start the packet with the Sync Byte
    packet = bytearray([SYNC_BYTE])
    
    window.fill((0, 0, 0))

    for y in range(SIZE):
        for x in range(SIZE):
            # Calculate Ring logic
            ring_id = get_ring_index(x, y)
            color = ring_colors[ring_id]

            # Draw to local screen for preview
            rect = (x * PIXEL_SIZE, y * PIXEL_SIZE, PIXEL_SIZE - 2, PIXEL_SIZE - 2)
            pygame.draw.rect(window, color, rect)

            # ADD TO BINARY PACKET
            # Note: We take the R, G, B directly from the Pygame Color object
            packet.append(color.r)
            packet.append(color.g)
            packet.append(color.b)

    # 4. SEND TO ESP32
    if hardware_connected and len(packet) == 193:
        ser.write(packet)

    pygame.display.flip()
    clock.tick(FPS)

    frame += 1

pygame.quit()
if hardware_connected:
    ser.close()