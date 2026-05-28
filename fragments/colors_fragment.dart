import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:smart_elegant/MyTheme/themes.dart';

class ColorsFragment extends StatefulWidget {
  const ColorsFragment({super.key});

  @override
  State<ColorsFragment> createState() => _ColorsFragmentState();
}

class _ColorsFragmentState extends State<ColorsFragment> {
  Color _activeSelectedColor = const Color(0xFF00E5FF);
  bool _isTransmitting = false;
  double _luminanceIntensity = 80.0;

  // ====== PROTOCOL CONFIGURATION STATE MAP ======
  // Default tracking parameters to safely maintain relay line synchronization
  int _relayStateBaseline = 1; // 1 = ON, 0 = OFF (Ensures strip remains powered during color drags)

  // BLE Configuration Parameters matched to your central setup
  BluetoothDevice? targetDevice;
  BluetoothCharacteristic? _rgbCharacteristic;
  StreamSubscription<List<BluetoothDevice>>? _connectedDevicesSub;

  final String targetServiceUuid = "4fafc201-1fb5-459e-8fcc-c5c9c331914b";
  final String targetCharacteristicUuid = "beb5483e-36e1-4688-b7f5-ea07361b26a8";

  final List<Map<String, dynamic>> _ledColorPresets = [
    {"name": "Crimson Storm", "color": const Color(0xFFFF1744)},
    {"name": "Neon Matrix", "color": const Color(0xFF00E676)},
    {"name": "Deep Ocean", "color": const Color(0xFF2979FF)},
    {"name": "Cyber Violet", "color": const Color(0xFFD500F9)},
    {"name": "Solar Flare", "color": const Color(0xFFFFEA00)},
    {"name": "Electric Cyan", "color": const Color(0xFF00E5FF)},
    {"name": "Hot Magenta", "color": const Color(0xFFF50057)},
    {"name": "Pure White", "color": const Color(0xFFFFFFFF)},
  ];

  @override
  void initState() {
    super.initState();
    _hookExistingBleConnection();
  }

  @override
  void dispose() {
    _connectedDevicesSub?.cancel();
    super.dispose();
  }

  // Locates currently connected devices and binds the active data pipeline characteristics
  void _hookExistingBleConnection() {
    _connectedDevicesSub = Stream.periodic(const Duration(seconds: 2))
        .asyncMap((_) => FlutterBluePlus.connectedSystemDevices)
        .listen((devices) async {
      for (var device in devices) {
        // Look for our specific ESP32 identifier or service profile
        List<BluetoothService> services = await device.discoverServices();
        for (var service in services) {
          if (service.uuid.toString().toLowerCase() == targetServiceUuid.toLowerCase()) {
            for (var characteristic in service.characteristics) {
              if (characteristic.uuid.toString().toLowerCase() == targetCharacteristicUuid.toLowerCase()) {
                if (mounted) {
                  setState(() {
                    targetDevice = device;
                    _rgbCharacteristic = characteristic;
                  });
                }
                return;
              }
            }
          }
        }
      }
    });
  }

  // ====== MODIFIED FOR 5-BYTE HARDWARE ARRAY ALIGNMENT ======
  // Unified communication method sending 5 structural bytes over the air
  Future<void> _dispatchStateToEsp32(Color color, int intensity) async {
    if (_rgbCharacteristic == null) {
      debugPrint("BLE channel unlinked. Operation skipped.");
      return;
    }

    if (mounted) {
      setState(() {
        _isTransmitting = true;
      });
    }

    try {
      // Constructs the updated 5-byte hardware protocol packet:
      // [Red, Green, Blue, Intensity, RelayStatus]
      List<int> payload = [
        color.red,
        color.green,
        color.blue,
        intensity,
        _relayStateBaseline,
      ];

      // Switched withoutResponse to true for low-latency dragging responsiveness
      await _rgbCharacteristic!.write(payload, withoutResponse: true);
      debugPrint("Dispatched 5-Byte BLE Packet: RGB(${color.red},${color.green},${color.blue}) | Intensity: $intensity% | Relay: $_relayStateBaseline");
    } catch (bleError) {
      debugPrint("BLE data packet transmission failure: $bleError");
    } finally {
      if (mounted) {
        setState(() {
          _isTransmitting = false;
        });
      }
    }
  }

  void _onPresetColorSelected(Color selectedColor) {
    setState(() {
      _activeSelectedColor = selectedColor;
    });
    _dispatchStateToEsp32(selectedColor, _luminanceIntensity.toInt());
  }

  @override
  Widget build(BuildContext context) {
    final bool isHardwareLinked = _rgbCharacteristic != null;

    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          "Hardware Controller",
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 20),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child: Row(
              children: [
                Icon(
                  Icons.circle,
                  size: 12,
                  color: isHardwareLinked ? Colors.greenAccent : Colors.redAccent,
                ),
                const SizedBox(width: 6),
                Text(
                  isHardwareLinked ? "BLE ONLINE" : "BLE OFFLINE",
                  style: TextStyle(
                    color: isHardwareLinked ? Colors.greenAccent : Colors.redAccent,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          )
        ],
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHardwareStatusBanner(),
            const SizedBox(height: 24),

            // ====== NATIVE CUSTOM COLOR PALETTE PICKER ======
            const Text(
              "Custom Hue Selection Palette",
              style: TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w600, letterSpacing: 0.8),
            ),
            const SizedBox(height: 12),
            _buildNativeColorPickerPalette(),

            const SizedBox(height: 28),
            const Text(
              "LED Visualizer Color Matrix",
              style: TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w600, letterSpacing: 0.8),
            ),
            const SizedBox(height: 12),
            _buildColorPickerGridView(),
            const SizedBox(height: 28),
            _buildCustomBrightnessSlider(),
          ],
        ),
      ),
    );
  }

  // Custom UI Component providing smooth spectrum picking capabilities
  Widget _buildNativeColorPickerPalette() {
    return Container(
      width: double.infinity,
      height: 48,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: GestureDetector(
          onPanUpdate: (details) => _handleColorSelectionHandling(details.localPosition, context),
          onTapDown: (details) => _handleColorSelectionHandling(details.localPosition, context),
          child: CustomPaint(
            painter: SpectrumGradientPainter(),
            child: Container(),
          ),
        ),
      ),
    );
  }

  void _handleColorSelectionHandling(Offset localPosition, BuildContext context) {
    final RenderBox? renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null) return;

    // Calculate interactive percentage across spectrum boundaries
    double widthConstraint = renderBox.size.width - 40; // Normalize boundaries relative to page margins
    double percentage = localPosition.dx.clamp(0.0, widthConstraint) / widthConstraint;

    // Map percentage to the exact HSV Color Wheel degree angle (0 to 360 degrees)
    double hueDegreeValue = percentage * 360.0;
    Color pickedColor = HSVColor.fromAHSV(1.0, hueDegreeValue, 1.0, 1.0).toColor();

    setState(() {
      _activeSelectedColor = pickedColor;
    });
    _dispatchStateToEsp32(pickedColor, _luminanceIntensity.toInt());
  }

  Widget _buildHardwareStatusBanner() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.04),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.06)),
      ),
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: _activeSelectedColor.withOpacity(0.15),
              shape: BoxShape.circle,
              border: Border.all(color: _activeSelectedColor, width: 3),
              boxShadow: [
                BoxShadow(
                  color: _activeSelectedColor.withOpacity(0.3),
                  blurRadius: 12,
                  spreadRadius: 2,
                )
              ],
            ),
            child: Icon(Icons.wb_incandescent_rounded, color: _activeSelectedColor, size: 26),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Visualizer Node Status",
                  style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  _isTransmitting ? "Syncing data arrays..." : "Connected & Sync'd",
                  style: TextStyle(
                    color: _isTransmitting ? Colors.amberAccent : Colors.white54,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildColorPickerGridView() {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _ledColorPresets.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 2.3,
      ),
      itemBuilder: (context, index) {
        final item = _ledColorPresets[index];
        final Color currentSwatchColor = item["color"];
        final String swatchName = item["name"];
        final bool isMatchedActive = _activeSelectedColor.value == currentSwatchColor.value;

        return GestureDetector(
          onTap: () => _onPresetColorSelected(currentSwatchColor),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            decoration: BoxDecoration(
              color: isMatchedActive ? currentSwatchColor.withOpacity(0.12) : Colors.white.withOpacity(0.02),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isMatchedActive ? currentSwatchColor : Colors.white.withOpacity(0.06),
                width: isMatchedActive ? 2 : 1,
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: currentSwatchColor,
                    shape: BoxShape.circle,
                    boxShadow: [
                      if (isMatchedActive)
                        BoxShadow(color: currentSwatchColor.withOpacity(0.5), blurRadius: 6, spreadRadius: 1)
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    swatchName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isMatchedActive ? Colors.white : Colors.white60,
                      fontWeight: isMatchedActive ? FontWeight.bold : FontWeight.normal,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCustomBrightnessSlider() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.02),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withOpacity(0.04)),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text("Luminance Intensity", style: TextStyle(color: Colors.white70, fontSize: 13)),
              Text(
                "${_luminanceIntensity.toInt()}%",
                style: TextStyle(color: _activeSelectedColor, fontSize: 13, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          Slider(
            value: _luminanceIntensity,
            min: 0,
            max: 100,
            activeColor: _activeSelectedColor,
            inactiveColor: Colors.white12,
            onChanged: (double newValue) {
              setState(() {
                _luminanceIntensity = newValue;
              });
            },
            onChangeEnd: (double finalValue) {
              _dispatchStateToEsp32(_activeSelectedColor, finalValue.toInt());
            },
          ),
        ],
      ),
    );
  }
}

// Renders a smooth, uniform color spectrum layout on top of the native canvas profile
class SpectrumGradientPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Rect boundingBox = Rect.fromLTWH(0, 0, size.width, size.height);

    final List<Color> multiColorSpectrumColors = [
      const Color(0xFFFF0000), // Red
      const Color(0xFFFFFF00), // Yellow
      const Color(0xFF00FF00), // Green
      const Color(0xFF00FFFF), // Cyan
      const Color(0xFF0000FF), // Blue
      const Color(0xFFFF00FF), // Magenta
      const Color(0xFFFF0000), // Back to Red safely closing loop boundaries
    ];

    final Paint gradientRenderBrush = Paint()
      ..shader = LinearGradient(colors: multiColorSpectrumColors).createShader(boundingBox)
      ..style = PaintingStyle.fill;

    canvas.drawRect(boundingBox, gradientRenderBrush);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}