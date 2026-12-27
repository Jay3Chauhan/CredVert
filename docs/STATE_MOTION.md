# Credvert screen and motion audit

Each illustration is a transparent local vector file in [assets/lottie](../assets/lottie/). The same artwork works on both canvases. The three loading dots inherit the foreground color of the surrounding control.

## Screen coverage

| Screen or surface | Motion and state handling |
| --- | --- |
| Startup | Card fan enters once. Dots show ongoing initialization. Reduced motion uses a loading label. |
| App lock | Vault illustration accompanies the biometric prompt. The reveal timer keeps its measured countdown. |
| Sign in and password reset | Busy buttons show dots. Failures and completed resets use the shared toast. |
| Main shell | Content owns its state. Full-page errors on tabs leave room for navigation. |
| Home and advisor | Initial recommendations use skeletons. Dots show refresh progress. Failed refreshes keep earlier results with a retry notice. Local ranking explains its source. A paused feature uses the pause illustration. |
| Wallet | Skeleton, empty wallet, offline, error and saved-card fallback have distinct presentations. Refreshing leaves saved cards available. |
| Add or edit card | Save buttons show progress and completed actions use shared feedback. |
| Spend Insights | Existing chart placeholders and empty-state artwork remain. Failed loads offer retry. Scanning and backup use compact progress, offline and failure indicators. |
| Transactions | Loading and read failures are separate from a successful search with no matches. |
| Add transaction | Manual entry and pasted SMS use busy buttons and result toasts. |
| SMS consent and tracking settings | Permission and scan buttons show progress. Existing privacy text and Android-specific permission guidance remain visible. |
| Explore | Skeleton rows, local-catalog banner, no matches, pagination dots and retry notices. Empty and full error views account for the comparison tray. |
| Card picker | Keeps wallet matches visible while the catalog loads. Failed requests offer retry. Local-only matches are labeled. |
| Card details | Retains the summary while details refresh. Local and failed requests offer retry. Shortlist changes use confirmation or failure feedback. |
| Compare | A card pair prompts selection. The local comparison stays visible during a live request. Failed requests show a compact retry notice. |
| Rewards | A paused calculator has a dedicated illustration. Working charts keep their numeric progress. |
| Account | Sync uses the actual wallet and catalog result. A partial refresh displays a warning. |
| Help and Shortlist | Loading cards, retryable offline and general errors, successful empty responses and failed refreshes have separate presentations. |
| AI assistant | Welcome, searching, writing and confirmed actions have distinct artwork. Failed replies use a small offline or alert mark beside the message. |
| Chat history | Skeleton rows, empty history and retryable load failures. Existing chats remain accessible after a failed refresh. |
| Maintenance | Gear and wrench illustration with progress during a retry. |
| Required and optional updates | Phone illustration and scrollable actions. The store button depends on the platform URL in remote config. |
| Blocking announcement and banner | Keep the severity color and megaphone. Announcement content can be informational, promotional or urgent. |

## Playback and verification

Only pending work loops. The app displays the final frame when the operating system requests reduced motion. Adjacent text identifies each state. A missing animation falls back to an icon.

Run `flutter analyze --no-pub` and `flutter test --no-pub` after dependency setup. The illustration tests render every composition at the beginning, middle and end. The state tests cover light and dark themes, retries, cached data, larger text, short screens and reduced motion.

The iPhone simulator captures use the app widgets and controlled responses. Android SMS permissions, biometric hardware, live outages and store destinations require separate device or service checks.
