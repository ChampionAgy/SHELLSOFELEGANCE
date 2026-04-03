import speech_recognition as sr
import pyttsx3
import datetime
import os
from gtts import gTTS
from playsound import playsound
import os

def speak(text):
    print("Assistant:", text)
    
    tts = gTTS(text=text, lang='en')
    filename = "voice.mp3"
    tts.save(filename)
    
    playsound(filename)
    os.remove(filename)
# Optional: Windows volume control
try:
    from pycaw.pycaw import AudioUtilities, IAudioEndpointVolume
    from ctypes import cast, POINTER
    from comtypes import CLSCTX_ALL
    volume_control_available = True
except:
    volume_control_available = False


# Initialize recognizer and speaker
recognizer = sr.Recognizer()
engine = pyttsx3.init()

def speak(text):
    print("Assistant:", text)
    engine.say(text)
    engine.runAndWait()

def listen():
    with sr.Microphone() as source:
        print("Listening...")
        recognizer.adjust_for_ambient_noise(source)
        audio = recognizer.listen(source)

        try:
            command = recognizer.recognize_google(audio)
            print("You said:", command)
            return command.lower()
        except sr.UnknownValueError:
            speak("Sorry, I didn't understand.")
            return ""
        except sr.RequestError:
            speak("Network error.")
            return ""


def get_time():
    now = datetime.datetime.now()
    current_time = now.strftime("%H:%M")
    speak(f"The time is {current_time}")


def lower_volume():
    if volume_control_available:
        devices = AudioUtilities.GetSpeakers()
        interface = devices.Activate(
            IAudioEndpointVolume._iid_, CLSCTX_ALL, None)
        volume = cast(interface, POINTER(IAudioEndpointVolume))

        current = volume.GetMasterVolumeLevelScalar()
        new_volume = max(0.0, current - 0.2)
        volume.SetMasterVolumeLevelScalar(new_volume, None)

        speak("Volume lowered")
    else:
        speak("Volume control not supported on this system")


def raise_volume():
    if volume_control_available:
        devices = AudioUtilities.GetSpeakers()
        interface = devices.Activate(
            IAudioEndpointVolume._iid_, CLSCTX_ALL, None)
        volume = cast(interface, POINTER(IAudioEndpointVolume))

        current = volume.GetMasterVolumeLevelScalar()
        new_volume = min(1.0, current + 0.2)
        volume.SetMasterVolumeLevelScalar(new_volume, None)

        speak("Volume increased")
    else:
        speak("Volume control not supported on this system")


def process_command(command):
    if "time" in command:
        get_time()

    elif "lower volume" in command or "reduce volume" in command:
        lower_volume()

    elif "increase volume" in command or "raise volume" in command:
        raise_volume()

    elif "exit" in command or "stop" in command:
        speak("Goodbye!")
        exit()

    else:
        speak("Command not recognized")


# Main loop
if __name__ == "__main__":
    speak("Voice assistant started")

    while True:
        command = listen()
        if command:
            process_command(command)