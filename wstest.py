from rpi_ws281x import PixelStrip, Color

strip = PixelStrip(30, 18)  # 30 LEDs on GPIO18
strip.begin()

for i in range(strip.numPixels()):
    strip.setPixelColor(i, Color(255, 0, 0))
strip.show()
