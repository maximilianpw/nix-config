{pkgs}:
pkgs.runCommand "opencode-quota-regression" {nativeBuildInputs = [pkgs.bun];} ''
  cp -r ${../modules/cliproxyapi/opencode-quota} quota
  cd quota
  HOME=$TMPDIR bun test ./quota.test.js
  touch "$out"
''
