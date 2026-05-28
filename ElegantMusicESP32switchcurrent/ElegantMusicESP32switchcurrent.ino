#include <BLEDevice.h>
#include <BLEUtils.h>
#include <BLEServer.h>

// ====== CONFIGURATION ======
#define LED_PIN 4 // Built-in LED pin on most ESP32 development boards

// Your exact custom UUIDs matching the Flutter App
#define SERVICE_UUID        "4fafc201-1fb5-459e-8fcc-c5c9c331914b"
#define CHARACTERISTIC_UUID "beb5483e-36e1-4688-b7f5-ea07361b26a8"

// final String targetServiceUuid = "4fafc201-1fb5-459e-8fcc-c5c9c331914b";
// final String targetCharacteristicUuid = "beb5483e-36e1-4688-b7f5-ea07361b26a8";

bool deviceConnected = false;

// ====== SERVER CALLBACKS ======
class MyServerCallbacks: public BLEServerCallbacks {
    void onConnect(BLEServer* pServer) {
      deviceConnected = true;
      Serial.println(">>> Flutter App Connected!");
    };

    void onDisconnect(BLEServer* pServer) {
      deviceConnected = false;
      Serial.println(">>> Flutter App Disconnected. Restarting Advertising...");
      // Restart advertising so the app can reconnect later
      pServer->getAdvertising()->start();
    }
};

// ====== CHARACTERISTIC CALLBACKS ======
class MyCharacteristicCallbacks: public BLECharacteristicCallbacks {
    void onWrite(BLECharacteristic *pCharacteristic) {
      // Retrieve the pointer to the raw byte array
      uint8_t* data = pCharacteristic->getData();
      size_t len = pCharacteristic->getLength();

      Serial.print(">>> Received packet length: ");
      Serial.println(len);

      // Your Flutter app sends an extended 5-byte structure: [R, G, B, Intensity, SwitchState]
      if (len >= 5) {
        int r = data[0];
        int g = data[1];
        int b = data[2];
        int intensity = data[3];
        int switchState = data[4]; // 5th byte: 1 for ON, 0 for OFF

        // Print debug information to the Serial Monitor
        Serial.printf("RGB: (%d, %d, %d) | Intensity: %d%% | Switch State: %d\n", r, g, b, intensity, switchState);

        // Control the physical LED based on the 5th byte
        if (switchState == 1) {
          digitalWrite(LED_PIN, LOW);
          Serial.println(">>> LED turned ON");
        } else {
          digitalWrite(LED_PIN, HIGH);
          Serial.println(">>> LED turned OFF");
        }
      } else {
        Serial.println("Error: Received payload is shorter than 5 bytes.");
      }
    }
};

void setup() {
  Serial.begin(115200);
  
  // Initialize the target LED pin as an output
  pinMode(LED_PIN, OUTPUT);
  digitalWrite(LED_PIN, HIGH); // Start with LED off

  Serial.println("Initializing ESP32 BLE Server...");

  // Initialize BLE Device
  BLEDevice::init("ESP32_Elegant_Link");

  // Create the BLE Server
  BLEServer *pServer = BLEDevice::createServer();
  pServer->setCallbacks(new MyServerCallbacks());

  // Create the BLE Service
  BLEService *pService = pServer->createService(SERVICE_UUID);

  // Create the BLE Characteristic
  // Crucial: We explicitly declare PROPERTY_WRITE and PROPERTY_WRITE_NR 
  // so FlutterBluePlus registers it as a writable pipe.
  BLECharacteristic *pCharacteristic = pService->createCharacteristic(
                                         CHARACTERISTIC_UUID,
                                         BLECharacteristic::PROPERTY_READ  |
                                         BLECharacteristic::PROPERTY_WRITE |
                                         BLECharacteristic::PROPERTY_WRITE_NR
                                       );

  // Bind the incoming write handlers to our custom class
  pCharacteristic->setCallbacks(new MyCharacteristicCallbacks());

  // Start the service
  pService->start();

  // Configure and start BLE Advertising
  BLEAdvertising *pAdvertising = BLEDevice::getAdvertising();
  pAdvertising->addServiceUUID(SERVICE_UUID);
  pAdvertising->setScanResponse(true);
  pAdvertising->setMinPreferred(0x06);  // Helps with iOS connection speed
  pAdvertising->setMinPreferred(0x12);
  
  BLEDevice::startAdvertising();
  Serial.println(">>> BLE Server is live! Awaiting Flutter connection...");
}

void loop() {
  // The BLE stack handles events asynchronously via callbacks, 
  // leaving the main loop open for other tasks.
  delay(10); 
}