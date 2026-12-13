"""Inject the optional plugin into a freshly extracted Godot Android template."""
from pathlib import Path
import re, shutil

here = Path(__file__).resolve().parent
game = here.parents[1]
build = game / 'android/build'
config = (game/'scripts/play_toy.gd').read_text()
app = re.search(r'^const PROJECT = "([0-9]*)"', config, re.M)[1]
if not app or 'const ANDROID_READY = true' not in config.splitlines():
    print("Play Games disabled (Android OAuth pending)")
    exit(0)
if 'package/unique_name="com.pabloprieto.crazyattack"' not in (game/'export_presets.cfg').read_text().splitlines():
    raise SystemExit("Unexpected Android package for Toy Soldier Z")
main = build if (build/'AndroidManifest.xml').is_file() else build/'src/main'
source = build/'src' if main == build else main/'java'
manifest = main/'AndroidManifest.xml'
s = manifest.read_text()
assert '</application>' in s
manifest.write_text(s.replace('</application>', '''
    <meta-data android:name="com.google.android.gms.games.APP_ID" android:value="@string/toy_games_id"/>
    <meta-data android:name="org.godotengine.plugin.v2.ToyGames" android:value="com.pabloprieto.crazyattack.games.ToyGames"/>
    </application>'''))
res = main/'res/values/toy_games.xml'
res.parent.mkdir(exist_ok=True, parents=True)
res.write_text(f'<resources><string name="toy_games_id" translatable="false">{app}</string></resources>')
java = source/'com/pabloprieto/crazyattack/games/ToyGames.java'
java.parent.mkdir(exist_ok=True, parents=True)
shutil.copy(here/'ToyGames.java', java)
with (build/'build.gradle').open('a') as f:
    f.write('\ndependencies { implementation "com.google.android.gms:play-services-games-v2:22.1.0" }\n')
