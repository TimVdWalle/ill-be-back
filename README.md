# IllBeBack

A macOS menu bar app and desktop widget that keeps an eye on the usage limits
of your AI coding assistants, and warns you before Judgment Day: the day your
credits run out.

> [!NOTE]
> This project is vibe coded: it was written almost entirely by an AI coding
> assistant, with a human steering, testing and reviewing. It works on the
> author's machine, but expect rough edges and review the code before relying
> on it.

## Providers

| Provider | Limits | How it is read |
|---|---|---|
| **GitHub Copilot** | Monthly AI credits | The private `github.com/github-copilot/chat/entitlement` endpoint, using the GitHub session of the built-in sign-in window. GitHub's official billing API only reports consumption, not the included allowance. |
| **Claude** (Pro/Max) | 5-hour and weekly limits, in percent | Claude Code's `/usage` command (`claude -p /usage --output-format stream-json`), whose documented `usage_report` lists the subscription's rate limits. It is answered locally and uses no tokens. Requires Claude Code, signed in with your subscription. |
| **ChatGPT** (Codex) | 5-hour and weekly Codex limits, in percent | The documented `account/rateLimits/read` request of `codex app-server`. Requires the Codex CLI (`brew install codex`), signed in with ChatGPT (`codex login`). |

Anthropic's and OpenAI's admin usage APIs only cover API (Console/Platform)
organizations, not Claude or ChatGPT subscriptions, so they are not used.
All providers are enabled on first launch; turn off the ones you do not use in
the settings.

## Features

- Desktop widget (small, medium and large) showing the most important limit
  of every enabled provider: the forecast limit with the highest usage, e.g.
  Copilot's monthly credits or Claude's weekly limit. The outlook is:
  - **On track** (green): projected usage stays below 90% of the limit
  - **Reaching limit** (orange): projected usage ends up between 90% and 100%
  - **Shortage** (red): projected usage exceeds the limit, with the expected
    depletion day

  The large widget charts the usage on each of the last 14 days, with
  non-working days in grey and estimated days faded. Short windows (such as
  the 5-hour limits) are not forecast; their colour reflects the current usage.
- Menu bar app listing every limit of every enabled provider with its reset
  time and forecast. It refreshes at most once every 15 minutes per provider
  (including after launch or wake), unless refreshed manually. Optionally shows
  the current and/or projected usage of each provider next to the menu bar
  icon, e.g. `GH 42%→98%  CL 23%→61%`.
- Configurable working days: by default every day counts, including
  weekends. Select the days that count in the settings (e.g. Monday to
  Friday).
- Usage history per day, week or month, for every forecast limit.

## How the forecast works

Providers only report the current usage, so IllBeBack records a snapshot on
every refresh and derives the consumption per day from them. Only working days
(every day by default, see the settings) count towards the forecast:

1. Usage between two snapshots is spread evenly over the working days in
   between and the day of the later snapshot. Non-working days therefore only
   get usage when a snapshot was taken on them; otherwise their usage ends up
   on the next day with a snapshot. On the first run, the usage so far is
   spread over the working days elapsed since the start of the period. Usage
   is only measured when the previous snapshot was taken the day before;
   otherwise it is an estimate, which is shown as such in the history.
2. The daily rate is a linearly weighted average of the last ten complete
   working days. Recent days weigh more, but never more than twice as much as
   the oldest one, so a single heavy day does not skew the forecast. Usage on
   non-working days is ignored. Early in a period, days from the previous
   period are used too. Days without data are filled with the average of the
   known days.
3. The projection is the current usage plus the daily rate for each working
   day left until the limit resets. Copilot's monthly period ends at midnight
   UTC on the reset date; weekly limits end on the local day they reset on.
   Snapshots whose reset dates are less than an hour apart belong to the same
   period, as some providers report slightly shifting reset times.

## Installation

IllBeBack requires macOS 14 (Sonoma) or later. Build and install it from
source (see below), or download `IllBeBack-<version>.zip` from the
[releases](https://github.com/TimVdWalle/ill-be-back/releases). The app is
ad-hoc signed and not notarized, so remove the quarantine attribute after
downloading: `xattr -dr com.apple.quarantine /Applications/IllBeBack.app`.

## Building

Building from source requires Xcode 16 or later and
[XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).


```sh
make install   # builds a release version and copies it to /Applications
make test      # runs the unit tests
```

Use `make install INSTALL_DIR=~/Applications` to install elsewhere. To work in
Xcode, run `make generate` and open `IllBeBack.xcodeproj`.

The app is ad-hoc signed and does not need an Apple Developer account. To sign
with your own team, copy `Config/Local.xcconfig.example` to
`Config/Local.xcconfig` and fill in your team ID.

## Releasing

Releases are published with the release script, which requires an
authenticated [GitHub CLI](https://cli.github.com) with push access to this
repository:

```sh
bin/release 1.0.0
```

The script:

1. Checks that `main` is clean and in sync with `origin/main`, and that the
   tag does not exist yet.
2. Runs the unit tests, then tags the current commit as `v1.0.0` and pushes
   the tag.
3. Waits for the release workflow, which builds a universal app and attaches
   `IllBeBack-<version>.zip` to a GitHub release.

## Usage

1. Launch IllBeBack. A gauge icon appears in the menu bar.
2. Set up the providers you use:
   - **Copilot:** choose **Sign In to GitHub…** in the menu and sign in.
   - **Claude:** install [Claude Code](https://code.claude.com) and sign in
     with your Claude subscription (`claude`, then `/login`).
   - **ChatGPT:** install the Codex CLI (`brew install codex`) and sign in
     with ChatGPT (`codex login`).

   The menu then shows every limit with its reset time and forecast.
3. Choose **Settings…** to enable or disable providers, sign out of GitHub,
   pick the working days, launch IllBeBack at login, or choose which usage is
   shown next to the menu bar icon. Choose **Show History…** to see the usage
   of a limit per day (a month at a time), week or month; hover over a bar to
   see its value.
4. Right-click the desktop, choose **Edit Widgets…**, search for
   **IllBeBack**, and drag the small, medium or large widget onto the desktop.

## Privacy

- **Copilot:** the GitHub session cookie of the built-in sign-in window stays
  in the app's WebKit data store and is only sent to github.com.
- **Claude** and **ChatGPT:** IllBeBack runs the `claude` and `codex` command
  line tools, which use their own stored credentials; IllBeBack never reads
  them.

Usage history (one snapshot per day and limit, for up to 400 days) is stored
in `~/Library/Application Support/IllBeBack/state.json`.

The Copilot endpoint is undocumented and the Claude and Codex interfaces are
young, so any of them may change or stop working at any time.

## Architecture

| Path                    | Description                                                    |
|-------------------------|----------------------------------------------------------------|
| `App/`                  | Menu bar app: sign-in, provider clients, state persistence     |
| `Widget/`               | WidgetKit extension rendering the shared state                 |
| `Shared/`               | SwiftUI helpers used by both the app and the widget            |
| `Packages/IllBeBackKit` | Response parsing, forecasting, shared state                    |
| `project.yml`           | XcodeGen project specification                                 |

The widget runs sandboxed, which normally requires an App Group to share data
with the app. As App Groups require a developer team, the widget instead
reads the state file through a read-only sandbox exception for
`~/Library/Application Support/IllBeBack/`.

## License

Released under the [MIT License](LICENSE).
