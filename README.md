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
| **ChatGPT** (Codex) | 5-hour and weekly Codex limits, in percent | The documented `account/rateLimits/read` request of `codex app-server`. Requires the Codex CLI signed in with ChatGPT; both can be set up from the settings. |

Anthropic's and OpenAI's admin usage APIs only cover API (Console/Platform)
organizations, not Claude or ChatGPT subscriptions, so they are not used.
All providers are enabled on first launch; turn off the ones you do not use in
the settings.

## Features

- **Menu bar:** each provider's logo followed by the usage of one of its
  limits, e.g. `42% 2h10m` after the Claude logo. By default this is the
  5-hour limit and the time until it resets. In the settings, choose the
  weekly/monthly limit or the most urgent one instead, which providers to
  show, and whether to show the current usage, the projected usage and the
  countdown. Copilot has no
  5-hour limit and always shows its monthly credits, as a percentage or in
  credits.
- **Panel:** clicking the menu bar item opens a bar per limit of every
  enabled provider, with the percentage used and when it resets (`2h 10m` for
  the 5-hour limits, `Mon` for weekly and `Jan 1` for monthly ones). A lighter
  part of the bar shows the projected usage at the reset. A warning line only
  appears for limits that are not on track, e.g. `5h runs out ~15:40, 1h 20m
  before reset`; hover over a limit for the details.
- **Desktop widget** (small, medium and large) showing the most important
  limit of every enabled provider: the forecast limit with the highest usage,
  e.g. Copilot's monthly credits or Claude's weekly limit. The large widget
  also shows the 5-hour limit, as does the medium widget with up to two
  providers enabled. The large widget charts the
  usage on each of the last 14 days, with non-working days in grey and
  estimated days faded.
- **History** of the usage per day, week or month, for every forecast limit.
- **Configurable working days:** by default every day counts, including
  weekends. Select the days that count in the settings (e.g. Monday to
  Friday).

Usage is refreshed at most once every 15 minutes per provider (including after
launch or wake), unless refreshed manually. A provider that has not been
updated for an hour gets a clock icon in the panel.

### Outlook

Limits are coloured by their outlook:

- **On track** (green): projected usage stays below 90% of the limit
- **Reaching limit** (orange): projected usage ends up between 90% and 100%
- **Shortage** (red): projected usage exceeds the limit, with the expected
  depletion day or time

## Installation

IllBeBack requires macOS 14 (Sonoma) or later. Build and install it from
source (see below), or download `IllBeBack-<version>.zip` from the
[releases](https://github.com/TimVdWalle/ill-be-back/releases). The app is
ad-hoc signed and not notarized, so remove the quarantine attribute after
downloading: `xattr -dr com.apple.quarantine /Applications/IllBeBack.app`.

## Usage

1. Launch IllBeBack. Its icon appears in the menu bar.
2. Set up the providers you use:
   - **Copilot:** choose **Set Up…** next to GitHub Copilot in the panel and
     sign in to GitHub.
   - **Claude:** install [Claude Code](https://code.claude.com) and sign in
     with your Claude subscription (`claude`, then `/login`).
   - **ChatGPT:** choose **Set Up…** next to ChatGPT in the panel. In the
     settings, **Install Codex…** installs the Codex CLI with Homebrew
     (`brew install codex`, or `npm install --global @openai/codex` without
     Homebrew), and **Sign In…** opens the ChatGPT sign-in page in your
     browser. Codex stores the credentials itself, as `codex login` does.
3. Use the buttons at the bottom of the panel to refresh, show the history,
   open the settings or quit. In the settings, enable or disable providers,
   sign out, pick the working days, launch IllBeBack at login, or choose what
   is shown in the menu bar.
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

## How the forecast works

Weekly and monthly limits are forecast from the usage per day. Providers only
report the current usage, so IllBeBack records a snapshot on every refresh and
derives the consumption per day from them. Only working days (every day by
default, see the settings) count towards the forecast:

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

Short windows such as the 5-hour limits reset too often for a daily rate.
Instead, the usage so far is extrapolated over the rest of the window: 30%
used two hours into a five-hour window means about 75% at the reset. This
starts ten minutes into the window, as earlier extrapolations swing too much.
Their colour is the worse of this pace and the current usage (orange from
70%, red from 90%).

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

## Checks

Run all required checks from any directory:

```sh
bin/check
```

It runs the unit tests with coverage and reports the line and region coverage
of every `IllBeBackKit` source file, builds the app and the widget, checks
Markdown links and whitespace, and tests the commit hook. Besides XcodeGen, it
needs `jq`, Python 3, and [rumdl](https://github.com/rvben/rumdl) at the
version in `.github/workflows/checks.yml`
(`pipx install rumdl==<version>`).

### Continuous integration

GitHub Actions runs `bin/check` (`.github/workflows/checks.yml`) on every pull
request and push to `main`, and shows the coverage on the run's summary page.
On pull requests it also checks whitespace and scans the new commits for
secrets with Gitleaks. Dependabot keeps the pinned actions up to date. When you
upgrade Gitleaks or rumdl, update its version in the workflow; the Gitleaks
download is checked against its published SHA-256 checksum.

## Git hook setup

After cloning, run from the repository root:

```sh
git config --local core.hooksPath .githooks
```

This setting replaces any previously configured hooks directory for this
repository. The hook adds an emoji to supported commit verbs, for example
`Add notifications` becomes `✨ Add notifications`. It does not reject
unsupported verbs, and needs `/bin/zsh`. To run only its tests:
`python3 .githooks/test_prepare_commit_msg.py`.

## Architecture

| Path                    | Description                                                     |
|-------------------------|-----------------------------------------------------------------|
| `App/`                  | Menu bar app: panel, settings, provider clients, persistence    |
| `Widget/`               | WidgetKit extension rendering the shared state                  |
| `Shared/`               | SwiftUI helpers used by both the app and the widget             |
| `Packages/IllBeBackKit` | Response parsing, forecasting, pace of short windows, state     |
| `project.yml`           | XcodeGen project specification                                  |

The widget runs sandboxed, which normally requires an App Group to share data
with the app. As App Groups require a developer team, the widget instead
reads the state file through a read-only sandbox exception for
`~/Library/Application Support/IllBeBack/`. The app itself is not sandboxed,
as it runs the `claude` and `codex` command line tools.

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

## License

Released under the [MIT License](LICENSE).

The provider logos in `App/Assets.xcassets` are from
[Simple Icons](https://simpleicons.org) (CC0). They are trademarks of their
respective owners and are only used to identify the providers.
