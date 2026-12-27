# OpenCorrect

A free Mac menu bar app that checks your writing in the apps you already use, keeps track of the
mistakes you make over and over, and drills you on them until they stop.

Everything runs on your Mac. OpenCorrect has no account, no analytics, and never connects to the internet.

<p>
  <img src="docs/card.png" width="300" alt="A correction card suggesting a fix">
</p>
<p>
  <img src="docs/slips.png" width="400" alt="The My slips tab, listing repeated mistakes">
  <img src="docs/practice.png" width="400" alt="The Practice tab">
</p>

The data in these screenshots is made up.

## Install

You need an Apple silicon Mac (M1 or later) with macOS 14 or later.

1. Download `OpenCorrect.zip` from the [latest release](https://github.com/mattiasrup-del/opencorrect/releases/latest), unzip it,
   and move OpenCorrect to your Applications folder.
2. Open it. macOS will refuse, because OpenCorrect isn't notarized (Apple charges $99 a year for that).
3. Go to **System Settings > Privacy & Security**, scroll down, and click **Open Anyway** next to OpenCorrect.
4. OpenCorrect then asks for Accessibility access, which is how it reads the text box you're typing in and puts fixes into it.

If you'd rather not run a download that Apple hasn't checked, [build it yourself](#building).

**After an update**, macOS may treat OpenCorrect as a new app and ignore the access you gave the old one. If that happens,
remove OpenCorrect from the list in **Privacy & Security > Accessibility** with the minus button, then turn it on again from the app.

## Using it

- Mistakes get underlined as you type. Hover or click one, then click the fix to accept it.
- It checks spelling, grammar, wrong words, punctuation and capitalization. Turn any of them off in Settings.
- The badge in the corner of a text box counts what's left. Click it to go through them one by
  one, or hit Accept all.
- Make the same mistake twice and it becomes practice. The number in the menu bar is how many are due.
- Pass a drill and it comes back later (1, 3, 7, 14, then 30 days). Make the mistake in real
  writing and it goes back to the start.

What counts as your mistake: things you typed and left wrong for a couple of seconds, sent, or
fixed with the app. Text that was already there, pasted text, and typos you fix right away don't count.

## Privacy

An app with Accessibility access can read a lot, so here is what OpenCorrect does with it.

- It reads the text box you're typing in and checks it on your Mac.
- It skips password fields and search boxes. It also stays out of a built-in list of terminals, code editors and
  password managers, which you can see in Settings. To turn it off in any other app, use the menu bar icon.
- It saves your mistakes, which app they were in, and the sentence around each one in
  `~/Library/Application Support/OpenCorrect/slips.db`. That file is not encrypted. Settings has a switch to stop saving
  sentences and a button to erase everything.
- The code that reads text is in [`app/Watcher.swift`](app/Watcher.swift).

## Known limits

- English only (American spelling).
- Tested in TextEdit and in Chrome text boxes. Safari, Google Docs and Electron apps such as Slack and Discord haven't
  been tested yet. [Reports](https://github.com/mattiasrup-del/opencorrect/issues) of what does and doesn't work are welcome.
- No Intel build.

## Building

You need the Xcode command line tools (`xcode-select --install`) and [Rust](https://rustup.rs).

    ./build.sh          # builds build/OpenCorrect.app; the first run also compiles the grammar engine
    ./install.sh        # builds, copies to ~/Applications, relaunches
    ./build-engine.sh   # recompiles the engine, only needed if you change engine/

Tests: `OPENCORRECT_DATA=/tmp/opencorrect-test build/OpenCorrect.app/Contents/MacOS/OpenCorrect --selftest`

The app is Swift, in `app/`. The grammar engine is [Harper](https://github.com/Automattic/harper) with a
[small patch](engine/PATCHES.md), called through a thin Rust wrapper in `engine/src/lib.rs`. OpenCorrect's own rules are in
`app/Engine.swift` and `app/Punctuation.swift`.

## Support

OpenCorrect is free, with nothing locked behind a payment. If it helps you, you can
[buy me a coffee](https://buymeacoffee.com/MRuprecht).

## License

[GPL-3.0](LICENSE). Harper is Apache 2.0. Licenses for everything bundled in the app are in
[THIRD_PARTY_LICENSES.txt](THIRD_PARTY_LICENSES.txt).
