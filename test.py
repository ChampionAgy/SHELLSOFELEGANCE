import serial
import time
import random

# --- CONFIGURATION ---
PORT = '/dev/ttyUSB0'        # Change to your actual port (e.g., /dev/ttyUSB0)
BAUD = 115200
SYNC_BYTE = 0xAA     # Must match the ESP32 SYNC_BYTE
NUM_PIXELS = 64      # 8x8 Matrix
SIZE = 8

def get_ring_index(x, y):
    """Calculates which of the 4 rings a pixel belongs to."""
    dist_x = min(x, (SIZE - 1) - x)
    dist_y = min(y, (SIZE - 1) - y)
    return min(dist_x, dist_y)

try:
    # Initialize Serial
    ser = serial.Serial(PORT, BAUD, timeout=0.1)
    time.sleep(2) # Wait for ESP32 reboot
    print(f"Connected to {PORT} in Binary Mode.")

    while True:
        # 1. Generate 4 random colors for the 4 rings
        ring_colors = [
            (random.randint(0, 255), random.randint(0, 255), random.randint(0, 255)) 
            for _ in range(4)
        ]

        # 2. Construct the Packet
        # Start with the Sync Byte
        packet = bytearray([SYNC_BYTE])

        # 3. Fill the packet with RGB data for all 64 pixels
        for y in range(SIZE):
            # Check if your matrix is Zig-Zag (Snake) or Progressive
            # If colors look 'shifted' on every other row, use the zigzag logic:
            # is_even = (y % 2 == 0)
            
            for x in range(SIZE):
                # Calculate which ring this (x,y) coordinate is in
                ring_id = get_ring_index(x, y)
                r, g, b = ring_colors[ring_id]

                # Append the 3 bytes for this pixel to our bytearray
                packet.append(r)
                packet.append(g)
                packet.append(b)

        # 4. Final Check: The packet MUST be 193 bytes (1 Sync + 64*3 RGB)
        if len(packet) == 193:
            ser.write(packet)
            # print(f"Sent frame: {len(packet)} bytes")
        else:
            print(f"Error: Packet size is {len(packet)}, expected 193.")

        # Control the speed of the animation
        time.sleep(0.5) 

except serial.SerialException as e:
    print(f"Serial Error: {e}")
except KeyboardInterrupt:
    print("\nStopping...")
finally:
    if 'ser' in locals():
        ser.close()