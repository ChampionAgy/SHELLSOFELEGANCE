# import serial
# import time
# import random

# # CONFIGURATION
# PORT = '/dev/ttyUSB0'  # Change to your port (e.g., /dev/ttyUSB0 on Linux/Mac)
# BAUD = 115200
# PIXELS = 64

# try:
#     # Initialize connection
#     ser = serial.Serial(PORT, BAUD, timeout=0.1)
#     time.sleep(2) # Give ESP32 time to reboot
#     print(f"Connected to {PORT}. Sending random data... Press Ctrl+C to stop.")

#     while True:
#         # Generate random target and color
#         target_pixel = random.randint(0, PIXELS - 1)
#         r = random.randint(0, 255)
#         g = random.randint(0, 255)
#         b = random.randint(0, 255)

#         # Create the command string "index,r,g,b\n"
#         command = f"{target_pixel},{r},{g},{b}\n"
        
#         # Send to ESP32
#         ser.write(command.encode('utf-8'))

#         # Adjust this sleep to change the "speed" of the randomizer
#         time.sleep(0.02) 

# except KeyboardInterrupt:
#     print("\nUser stopped the process.")
# except Exception as e:
#     print(f"Error: {e}")
# finally:
#     if 'ser' in locals():
#         ser.close()
#         print("Serial connection closed.")

import serial
import time
import random

# Configuration
PORT = '/dev/ttyUSB0'  # Update to your port
BAUD = 115200
SIZE = 8       # 8x8 Matrix
NUM_PIXELS = SIZE * SIZE

def get_ring_index(x, y):
    """
    Returns the ring index (0 to 3) for a coordinate in an 8x8 matrix.
    0 is the outermost edge, 3 is the center 2x2.
    """
    # Calculate distance from the closest edge
    dist_x = min(x, (SIZE - 1) - x)
    dist_y = min(y, (SIZE - 1) - y)
    
    # In an 8x8, the min distance directly gives us 4 rings (0, 1, 2, 3)
    return min(dist_x, dist_y)

try:
    ser = serial.Serial(PORT, BAUD, timeout=0.1)
    time.sleep(2)
    print("8x8 Ring Pattern started. Press Ctrl+C to stop.")

    while True:
        # Generate 4 random colors (one for each concentric ring)
        ring_colors = [
            (random.randint(0,255), random.randint(0,255), random.randint(0,255)) 
            for _ in range(4)
        ]

        # Iterate through the 8x8 grid
        for y in range(SIZE):
            for x in range(SIZE):
                ring_id = get_ring_index(x, y)
                r, g, b = ring_colors[ring_id]

                # 1D Index Calculation (Standard Progressive Layout)
                # If your matrix 'snakes' (zigzag), use:
                # pixel_index = (y * SIZE) + (x if y % 2 == 0 else (SIZE - 1 - x))
                pixel_index = (y * SIZE) + x
                
                ser.write(f"{pixel_index},{r},{g},{b}\n".encode())
        
        # Pause to view the pattern
        time.sleep(1.5) 

except KeyboardInterrupt:
    print("\nStopped.")
finally:
    if 'ser' in locals():
        ser.close()