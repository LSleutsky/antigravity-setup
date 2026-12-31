# React Native and Expo

- Trace navigation, deep links, background/foreground transitions, and remounts. Check stale screen state, duplicate listeners, and cleanup of native subscriptions.
- Check keyboard handling, safe areas, orientation, text scaling, touch targets, and screen-reader access for affected screens.
- For lists, animations, and gestures, check item identity, recycling, scroll position, and JS vs UI thread work; require measurements before recommending perf abstractions.
- Audit local storage and public build config (`EXPO_PUBLIC_*`) for exposed secrets, and verify native module compatibility against the installed Expo/RN SDK and target platforms.
- Challenge new native dependencies and platform forks against existing capabilities; preserve offline, cancellation, and retry behavior where required.
