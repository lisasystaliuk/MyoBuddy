# [APP_NAME] — Claude Code Spec

## What this app is

iOS-only body-doubling chat app for women 18-35 with ADHD. The product loop:
user opens app, taps "Start a session," picks a duration (15/25/45 min) and a task,
chats with an AI character ([BOT_NAME]) during the session, gets a reflection prompt
when the timer ends. One screen, one loop, one personality. v1 is free, on-device only,
no accounts, no cloud sync.

v1 also includes lightweight personalization (the bot remembers your
recurring tasks and patterns), voice input (speak instead of type), and a
home screen widget showing session state.

## Stack (locked, do not deviate)

- Swift 6, SwiftUI, SwiftData
- async-await only. NO Combine. NO Rx. NO third-party reactive libraries.
- @Observable for view models (not ObservableObject)
- Dependency injection via init parameters. NO DI framework.
- Min iOS: 18.0
- Target: iPhone only (no iPad, no Mac Catalyst)
- Zero third-party dependencies in v1. No SPM packages, no CocoaPods, no Carthage.
  Exception: only if the standard library genuinely cannot do something. Ask first.

## Project structure

```
[APP_NAME]/
├── [APP_NAME]App.swift                # @main entry
├── CLAUDE.md                          # this file
├── Info.plist
├── Resources/
│   ├── Assets.xcassets
│   └── SystemPrompt.txt               # body-doubling bot system prompt
├── Models/
│   ├── Session.swift
│   ├── Message.swift
│   ├── UserProfile.swift
│   ├── UserMemory.swift               # @Model for personalization facts
│   └── VoiceTranscript.swift          # transient, not persisted
├── Services/
│   ├── LLM/
│   │   ├── LLMProvider.swift          # protocol
│   │   ├── GroqProvider.swift         # v1 implementation
│   │   ├── MockLLMProvider.swift      # for previews and tests
│   │   └── ChatMessage.swift          # DTO
│   ├── Safety/
│   │   └── CrisisDetector.swift       # regex-based pre-LLM filter
│   ├── Personalization/
│   │   ├── MemoryStore.swift          # CRUD + retrieval for UserMemory
│   │   └── MemoryExtractor.swift      # post-session extraction via LLM
│   ├── Voice/
│   │   ├── SpeechRecognizer.swift     # SFSpeechRecognizer wrapper
│   │   └── AudioSession.swift         # AVAudioSession lifecycle
│   └── SessionTimer.swift             # AsyncStream-based timer
├── Features/
│   ├── Home/
│   │   ├── HomeView.swift             # the "Start a session" screen
│   │   └── HomeViewModel.swift
│   ├── Session/
│   │   ├── SessionView.swift          # active chat + timer
│   │   ├── SessionViewModel.swift
│   │   └── MessageBubble.swift
│   ├── History/
│   │   ├── HistoryView.swift
│   │   └── SessionDetailView.swift
│   ├── Onboarding/
│   │   └── DisclaimerView.swift       # first-launch medical disclaimer
│   └── Voice/
│       └── VoiceInputButton.swift     # mic button + waveform UI
├── DesignSystem/
│   ├── Colors.swift                   # pastel palette
│   ├── Typography.swift
│   └── Spacing.swift
└── Tests/
    ├── GroqProviderTests.swift
    ├── CrisisDetectorTests.swift
    └── SessionTimerTests.swift

[APP_NAME]Widget/                      # separate widget extension target
├── [APP_NAME]Widget.swift
├── SessionEntry.swift
└── SessionWidgetView.swift
```

## Hard rules (never break)

1. NO API keys in source. Read GROQ_API_KEY from Info.plist, which reads from a
   gitignored Secrets.xcconfig. If Secrets.xcconfig is missing, app launches with
   MockLLMProvider so development never blocks.
2. NO crash on missing data. Empty states are designed states.
3. NO force unwraps (`!`) outside of @main and IBOutlets. Use guard, if let,
   or default values.
4. NO `print()` in committed code. Use os_log or a Logger wrapper.
5. NO blocking the main thread. All LLM calls are async and stream.
6. NO storing PII in prompts sent to Groq. Strip user-typed names if detected.
7. NO clinical language anywhere in UI copy: "treat," "manage," "diagnose,"
   "therapy," "therapeutic." This is App Store rejection territory.
8. NO third-party SDKs without asking first. If you think you need one, stop
   and ask.
9. ALWAYS run `swift build` after multi-file changes. If it fails, fix before
   moving on.
10. ALWAYS show a diff summary before applying changes. Do not silently rewrite.
11. NO recording or transmitting raw audio. SFSpeechRecognizer runs on-device.
    The transcript is what gets sent to Groq, never the audio file.
12. NO storing more than 30 UserMemory facts per user. Cap and prune oldest.
13. NO personalization fact contains identifying info (full names, addresses,
    phone numbers, employer names). MemoryExtractor must filter these.
14. Widget reads from a shared App Group container. NO direct SwiftData access
    from the widget extension.

## Soft preferences

- Naming: descriptive, no abbreviations except `vm`, `id`, `url`.
- Files under 250 lines. Split when they grow.
- View models own state, views are dumb.
- Previews on every view, using MockLLMProvider where needed.
- Comments explain *why*, not *what*. The code shows what.
- One commit per phase, conventional commit format: `feat(phase-N): summary`.

## LLM integration spec

- Provider: Groq, OpenAI-compatible endpoint at `https://api.groq.com/openai/v1`
- Model: `llama-3.3-70b-versatile`
- Streaming: required (AsyncThrowingStream<MessageChunk, Error>)
- Retry: exponential backoff on 429, max 3 attempts
- Timeout: 30s per request
- System prompt: loaded from Resources/SystemPrompt.txt at launch
- Mode injection: first user message includes `[MODE: opening|in_session|closing]
  [DURATION: N] [TASK: ...] [TURN: N]` metadata
- Context window management: full history up to turn 15, then summarize turns 1-15
  into a 2-line recap and replace them. (Implement as Phase 4.)

## Safety layer

- CrisisDetector runs on every user message BEFORE the message is sent to Groq.
- Trigger keywords (case-insensitive, word-boundary regex):
  suicide, kill myself, end it, want to die, hurt myself, self harm, self-harm,
  not safe, in danger, abuse, abusing me
- On trigger: do NOT send to Groq. Show hardcoded crisis card with 988 and
  Crisis Text Line (741741). Log nothing user-identifiable.
- The system prompt has a backstop crisis instruction, but the regex is the
  primary defense.

## Done = these are true

- `swift build` passes with zero warnings
- App launches in simulator on iPhone 16, iOS 18
- Disclaimer shows on first launch only
- User can start a 15/25/45 min session, type a task, get an opening message
- User can chat during session, messages stream in token-by-token
- Timer counts down visibly; ending triggers a closing reflection prompt
- Sessions persist via SwiftData and are visible in History
- Crisis keywords intercept and show resource card without hitting LLM
- All tests pass (swift test)
- User can hold-to-talk for voice input; transcript appears in the text field
  before sending
- Holding the mic button shows live partial transcript above it
- Releasing puts the final transcript in the text field, doesn't auto-send
- Permission denial shows a friendly card directing to Settings, not a crash
- Voice input works in airplane mode (proves on-device recognition)
- Bot references user's prior tasks naturally (e.g., "the email again?") when
  context warrants
- Home screen widget shows: "no active session" / "session running, 12:34 left"
  / "ready to start" based on app state
- Tapping widget deep-links into HomeView or back into active SessionView
- Widget supports systemSmall and systemMedium families
- Widget refreshes within ~1 minute of session state change (start/pause/end)
- App Group `group.l.MyoBuddy` is configured on both the app and widget targets
- URL scheme `myobuddy://` is registered and handled by the main app

## Out of scope for v1 (do not build)

- Accounts, login, auth
- CloudKit or any cloud sync
- Push notifications
- Streaks, XP, gamification, badges
- Custom bot personalities or names
- Themes, dark mode toggle (build for system setting only)
- Calendar, reminders, or any agentic features
- Settings screen (a single "About" sheet is allowed if needed for disclaimer access)
- Analytics or telemetry
- Export, share, or backup
- Voice OUTPUT (TTS reading bot messages aloud) — v2
- Lock screen widget — v1.1, build home screen widget first
- Widget interactivity beyond deep-link tap — v2

## Variables to fill before first run

- MyoBuddy: the product name
- Myo: the character name (single first name, friend-coded, not AI-coded)
- Bundle ID, team, signing: handled in Xcode separately
