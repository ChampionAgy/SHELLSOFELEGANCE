import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:open_settings_plus/open_settings_plus.dart';
import 'package:smart_elegant/MyTheme/themes.dart';
import 'dart:ui';
// ElegantMusicESP32switchcurrent
class HomeFragment extends StatefulWidget {
  const HomeFragment({super.key});

  @override
  State<HomeFragment> createState() => _HomeFragmentState();
}

class _HomeFragmentState extends State<HomeFragment> with WidgetsBindingObserver {
  BluetoothAdapterState _bluetoothState = BluetoothAdapterState.unknown;
  StreamSubscription<BluetoothAdapterState>? _stateSubscription;
  bool _isAwaitingSystemReturn = false;

  BluetoothDevice? esp32Device;
  bool isBleConnected = false;
  Color bleStatusColor = Colors.red;
  String bleStatusText = "DISCONNECTED";

  StreamSubscription<BluetoothConnectionState>? connectionSubscription;

  // ====== SCANNING & LISTVIEW VARIABLES ======
  bool _isScanning = false;
  List<ScanResult> _scanResults = [];
  StreamSubscription<List<ScanResult>>? _scanResultsSubscription;

  // ====== STATE MANAGEMENT FOR EXTENDED 5-BYTE PACKET ======
  bool _switchValue = false;
  BluetoothCharacteristic? _targetWriteCharacteristic;

  // Track state constants to construct matching 5-byte structures
  int _currentRed = 0;
  int _currentGreen = 0;
  int _currentBlue = 255;
  int _currentIntensity = 100;

  // Exact custom Arduino UUIDs
  final String targetServiceUuid = "4fafc201-1fb5-459e-8fcc-c5c9c331914b";
  final String targetCharacteristicUuid = "beb5483e-36e1-4688-b7f5-ea07361b26a8";



  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _stateSubscription = FlutterBluePlus.adapterState.listen((state) {
      if (mounted) {
        setState(() {
          _bluetoothState = state;
        });
      }
    });

    _scanResultsSubscription = FlutterBluePlus.scanResults.listen((results) {
      if (mounted) {
        setState(() {
          _scanResults = results;
        });
      }
    });
  }

  @override
  void dispose() {
    _stateSubscription?.cancel();
    connectionSubscription?.cancel();
    _scanResultsSubscription?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed && _isAwaitingSystemReturn) {
      setState(() {
        _isAwaitingSystemReturn = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Returned to app. Status updated.")),
      );
    }
  }

  void _redirectToSystemBluetoothSettings() {
    setState(() {
      _isAwaitingSystemReturn = true;
    });
    try {
      switch (OpenSettingsPlus.shared) {
        case OpenSettingsPlusAndroid androidSettings:
          androidSettings.bluetooth();
          break;
        case OpenSettingsPlusIOS iosSettings:
          iosSettings.bluetooth();
          break;
        default:
          _showError("Platform configuration mismatch.");
      }
    } catch (e) {
      _showError("Could not open system settings: $e");
    }
  }

  Future<void> _startBleScan() async {
    if (_bluetoothState != BluetoothAdapterState.on) {
      _showError("Please enable Bluetooth hardware first.");
      return;
    }

    setState(() {
      _isScanning = true;
      _scanResults.clear();
    });

    try {
      await FlutterBluePlus.startScan(timeout: const Duration(seconds: 4));
    } catch (e) {
      _showError("Scan error: $e");
    }

    if (mounted) {
      setState(() {
        _isScanning = false;
      });
    }
  }

  void monitorEsp32Connection(BluetoothDevice device) {
    connectionSubscription?.cancel();
    esp32Device = device;

    connectionSubscription = device.connectionState.listen((BluetoothConnectionState state) async {
      final bool connected = (state == BluetoothConnectionState.connected);
      print(">>> Core Connection Stream Emitted State: $state");

      if (mounted) {
        setState(() {
          isBleConnected = connected;
          bleStatusColor = connected ? Colors.tealAccent : Colors.red;
          bleStatusText = connected ? "CONNECTED" : "DISCONNECTED";
          if (!connected) {
            _targetWriteCharacteristic = null;
          }
        });
      }

      if (connected) {
        try {
          if (Platform.isAndroid) {
            await device.requestConnectionPriority(connectionPriorityRequest: ConnectionPriority.high);
          }
          // Slightly increased delay allowing ESP32 GATT server to stabilize
          await Future.delayed(const Duration(milliseconds: 500));
          await device.requestMtu(512);
        } catch (e) {
          print("Handshake configuration tuning skipped: $e");
        }
        await _discoverEsp32Services(device);
      }
    });
  }

  Future<void> _discoverEsp32Services(BluetoothDevice device) async {
    try {
      // Force Android to clear the GATT cache before querying attributes
      if (Platform.isAndroid) {
        await device.clearGattCache();
        // Give the Android Bluetooth stack a brief moment to breathe
        await Future.delayed(const Duration(milliseconds: 200));
      }

      Guid searchingServiceGuid = Guid(targetServiceUuid);
      Guid searchingCharacteristicGuid = Guid(targetCharacteristicUuid);

      List<BluetoothService> services = await device.discoverServices();
      bool foundMatch = false;

      for (BluetoothService service in services) {
        if (service.uuid == searchingServiceGuid) {
          for (BluetoothCharacteristic characteristic in service.characteristics) {
            // FIXED: Removed the duplicated 'searching' typo here
            if (characteristic.uuid == searchingCharacteristicGuid) {
              if (mounted) {
                setState(() {
                  _targetWriteCharacteristic = characteristic;
                });
              }
              foundMatch = true;
              print(">>> SUCCESS: Target Characteristic Found and Activated Switch!");
              break;
            }
          }
        }
      }

      if (!foundMatch) {
        _showError("Connected, but target profile UUID wasn't found on ESP32.");
      }
    } catch (e) {
      print("Error exploring internal board profiles: $e");
      _showError("GATT Profile exploration failed.");
    }
  }

  Future<void> _sendSwitchState(bool value) async {
    setState(() {
      _switchValue = value;
    });

    if (_targetWriteCharacteristic == null) {
      _showError("ESP32 disconnected. State saved locally.");
      return;
    }

    try {
      List<int> bytesPayload = [
        _currentRed,
        _currentGreen,
        _currentBlue,
        _currentIntensity,
        value ? 1 : 0
      ];

      await _targetWriteCharacteristic!.write(
          bytesPayload,
          withoutResponse: _targetWriteCharacteristic!.properties.writeWithoutResponse
      );
    } catch (e) {
      _showError("Failed to transmit data packet: $e");
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final bool isBluetoothOn = _bluetoothState == BluetoothAdapterState.on;
    final String statusText = isBluetoothOn ? "ENABLED / POWERED ON" : "DISABLED / POWERED OFF";
    final Color statusColor = isBluetoothOn ? Colors.tealAccent : Colors.redAccent;

    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: MyColors.mainDark,
        elevation: 0,
        title: const Text(
          "Welcome, Champion!",
          style: TextStyle(fontFamily: 'Roboto', color: Colors.white),
        ),
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: Image.asset('assets/main_bg.jpg', fit: BoxFit.cover),
          ),
          Positioned.fill(
            child: Container(color: Colors.black.withOpacity(0.65)),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.bluetooth_audio_rounded,
                      size: 75,
                      color: MyColors.mainGreen.withOpacity(0.9),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      "Bluetooth Link Manager",
                      style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 30),

                    // ====== STATE MONITOR ======
                    ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 15.0, sigmaY: 15.0),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 20),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(24),
                            color: Colors.white.withOpacity(0.12),
                            border: Border.all(color: Colors.white.withOpacity(0.18), width: 1.5),
                          ),
                          child: Column(
                            children: [
                              const Text(
                                "REMOTE LINK STATUS",
                                style: TextStyle(color: Colors.white70, fontFamily: 'Roboto', fontSize: 14, fontWeight: FontWeight.w500),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                esp32Device != null ? bleStatusText : "NO DEVICE LINKED",
                                style: TextStyle(
                                    fontSize: 20,
                                    color: esp32Device != null ? bleStatusColor : Colors.amber,
                                    fontFamily: 'Roboto',
                                    fontWeight: FontWeight.bold
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // ====== SWITCH CONTROLLER BUTTON ======
                    ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 15.0, sigmaY: 15.0),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(24),
                            color: Colors.white.withOpacity(0.08),
                            border: Border.all(color: Colors.white.withOpacity(0.15), width: 1.5),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    _switchValue ? Icons.lightbulb_rounded : Icons.lightbulb_outline_rounded,
                                    color: _switchValue ? Colors.amberAccent : Colors.white60,
                                    size: 28,
                                  ),
                                  const SizedBox(width: 14),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        "ESP32 Command Switch",
                                        style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        _switchValue ? "STATUS: SENDING ON (1)" : "STATUS: SENDING OFF (0)",
                                        style: TextStyle(color: _switchValue ? Colors.tealAccent : Colors.white38, fontSize: 12),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              Switch.adaptive(
                                value: _switchValue,
                                activeColor: MyColors.mainGreen,
                                activeTrackColor: MyColors.mainGreen.withOpacity(0.3),
                                onChanged: _targetWriteCharacteristic != null
                                    ? (bool newValue) {
                                  _sendSwitchState(newValue);
                                }
                                    : null,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // SYSTEM ADAPTER CONTAINER
                    ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 15.0, sigmaY: 15.0),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(24),
                            color: Colors.white.withOpacity(0.06),
                            border: Border.all(color: Colors.white.withOpacity(0.1), width: 1.2),
                          ),
                          child: Column(
                            children: [
                              const Text(
                                "SYSTEM ADAPTER STATUS",
                                style: TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w500),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                statusText,
                                style: TextStyle(color: statusColor, fontSize: 18, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // DYNAMIC SCAN LISTVIEW CARD
                    if (_isScanning || _scanResults.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          width: double.infinity,
                          color: Colors.black.withOpacity(0.4),
                          constraints: const BoxConstraints(maxHeight: 200),
                          child: ListView.builder(
                            shrinkWrap: true,
                            itemCount: _scanResults.length,
                            itemBuilder: (context, index) {
                              final data = _scanResults[index];
                              final String deviceName = data.device.platformName.isNotEmpty
                                  ? data.device.platformName
                                  : data.device.remoteId.toString();

                              return ListTile(
                                leading: const Icon(Icons.bluetooth_searching, color: Colors.tealAccent),
                                title: Text(deviceName, style: const TextStyle(color: Colors.white, fontSize: 14)),
                                subtitle: Text(data.device.remoteId.toString(), style: const TextStyle(color: Colors.white38, fontSize: 11)),
                                trailing: const Icon(Icons.link, color: Colors.white),
                                onTap: () async {
                                  try {
                                    setState(() {
                                      _isScanning = false;
                                    });
                                    await FlutterBluePlus.stopScan();
                                    await Future.delayed(const Duration(milliseconds: 150));
                                  } catch (e) {
                                    print("Scanner termination clean-up skipped: $e");
                                  }

                                  try {
                                    monitorEsp32Connection(data.device);
                                    await data.device.connect(timeout: const Duration(seconds: 8), autoConnect: false);

                                    if (mounted) {
                                      setState(() {
                                        _scanResults.clear();
                                      });
                                    }
                                  } catch (e) {
                                    _showError("Direct hook pairing failed: $e");
                                  }
                                },
                              );
                            },
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: 24),
                    const Text(
                      "Tap below to pair audio peripherals or change devices directly within your smartphone system settings.",
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white60, fontSize: 13, height: 1.4),
                    ),
                    const SizedBox(height: 32),

                    SizedBox(
                      width: double.infinity,
                      height: 55,
                      child: ElevatedButton.icon(
                        onPressed: _redirectToSystemBluetoothSettings,
                        icon: const Icon(Icons.open_in_new_rounded, color: Colors.white, size: 20),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: MyColors.mainGreen,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          elevation: 3,
                        ),
                        label: const Text(
                          'Open System Bluetooth',
                          style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    SizedBox(
                      width: double.infinity,
                      height: 55,
                      child: ElevatedButton.icon(
                        onPressed: isBleConnected
                            ? () async {
                          await esp32Device?.disconnect();
                        }
                            : _isScanning
                            ? null
                            : _startBleScan,
                        icon: _isScanning
                            ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                            : Icon(
                          isBleConnected ? Icons.bluetooth_disabled : Icons.search,
                          color: Colors.white,
                        ),
                        label: Text(
                          isBleConnected
                              ? "Disconnect from ESP32"
                              : _isScanning
                              ? "Scanning Environment..."
                              : "Scan & Connect to ESP32",
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _isScanning ? Colors.grey[800] : bleStatusColor,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                      ),
                    )
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}