# Bunny Bridges

A cozy, ad-free bridge puzzle with bunnies. Play it at https://cyborgshadow.github.io/bunny-bridges/

Every burrow shows a number. Link the burrows with straight bridges, across or down, so each one gets exactly
its number. At most two bridges join the same pair, bridges never cross, and every burrow has to end up in one
connected network. When a burrow has the right number of bridges, its bunny pops out to say hi.

- Puzzles are generated on the fly (`app/lib/engine.dart`). A solver that only uses human reasoning grades each one
  Easy, Medium or Hard, and a puzzle is kept only if that solver finishes it, which also proves it has one answer.
  `test/engine_test.dart` double-checks that with a brute-force search.
- Hints explain the reasoning ("this burrow needs 4 and has room for exactly 4...").
- Levels, a daily puzzle, free play in five sizes and three difficulties, best times and bunny friends.
- No ads, no accounts, nothing collected. Progress stays on the device. Music and sound effects are synthesized in
  code, and all art is vector, drawn in code.

One Flutter codebase in `app/` builds the web, Android, iOS, Windows, macOS and Linux versions.

```
cd app
flutter test                      # puzzles, hints, sounds and layouts on 11 screens, light and dark, text up to 200%
SHOTS=1 flutter test test/layout_test.dart --update-goldens   # screenshots in test/goldens/
flutter build web --release --base-href /bunny-bridges/ --no-web-resources-cdn
```

The `Deploy web` workflow publishes `main` to GitHub Pages.
