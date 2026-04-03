from elevenlabs import play, generate

audio = generate(
    text="Hello, how can I help you?",
    voice="Rachel"
)

play(audio)