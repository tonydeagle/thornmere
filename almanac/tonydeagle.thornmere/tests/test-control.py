import sys
import os
import io
import json
import subprocess
import time
from pathlib import Path
from unittest.mock import patch
from tempfile import TemporaryDirectory
sys.path.insert(0,str(Path(__file__).resolve().parent.parent))
import control as c
sandbox = TemporaryDirectory()
def typed(text):
    return patch.object(sys,'stdin',io.TextIOWrapper(io.BytesIO(text.encode()+b'\n')))
def refused(error, call, *args):
    try:
        call(*args)
    except error:
        return True
    raise AssertionError('expected a refusal')
os.environ['XDG_RUNTIME_DIR'] = sandbox.name
c.THEMES = Path(sandbox.name)/'themes'
for edition in (c.DAY,c.NIGHT):
    (c.THEMES/edition/'backgrounds').mkdir(parents=True)
    (c.THEMES/edition/'colors.toml').touch()
p={}
assert c.decide(p,'tick','other',c.DAY,1) is None and not p
assert c.decide(p,'tick',c.NIGHT,c.DAY,1)==c.DAY
assert c.decide(p,'tick',c.NIGHT,c.DAY,1) is None
assert c.decide(p,'tick',c.DAY,c.NIGHT,2)==c.NIGHT
assert c.decide(p,'day',c.NIGHT,c.NIGHT,2)==c.DAY
assert c.decide(p,'tick',c.DAY,c.NIGHT,4) is None
assert c.decide(p,'auto',c.DAY,c.NIGHT,4)==c.NIGHT
with TemporaryDirectory() as temp, patch.object(c,'ROOT',Path(temp)), patch.object(c,'theme',return_value=c.NIGHT):
    idle=dict(enabled=True,inIdleCycle=False,screensaver=1800,lock=1800)
    def allow(locked=False,**changes):
        with patch.object(c,'ipc',side_effect=[str(locked).lower(),c.json.dumps(idle|changes)]):
            return c.allowed()
    assert allow()
    assert not any([allow(locked=True),allow(enabled=False),allow(inIdleCycle=True),allow(lock=120),allow(screensaver=0)])
    assert not allow(stayAwake=True) and not allow(appInhibitors=[{"app":"video"}])
    with patch.object(c,'ipc',side_effect=TimeoutError('omarchy-shell')):
        assert c.main(["preview-check"]) == 1
    assert c.main(['saver',c.DAY,'1']) == 0 and c.prefs()['saver'] is False
    assert not allow()
    c.save({})
    (c.ROOT/'toggles').mkdir()
    (c.ROOT/'toggles/screensaver-off').touch()
    assert not allow()
print('Theme ownership, manual overrides, duplicate ticks, saver and idle guards passed')

# Run real state transactions with an isolated theme file and no desktop calls.
with TemporaryDirectory() as temp, patch.object(c, 'ROOT', Path(temp)):
    active = c.ROOT / 'current/theme.name'
    active.parent.mkdir()
    active.write_text(c.NIGHT)
    def set_theme(*cmd, env=None):
        assert cmd[:2] == ('theme', 'set')
        active.write_text(cmd[2])
    with patch.object(c, 'omarchy', side_effect=set_theme) as apply:
        assert c.main(['tick',c.DAY,'100']) == 0 and c.theme() == c.DAY
        assert c.main(['tick',c.DAY,'100']) == 0 and apply.call_count == 1
        assert c.main(['night',c.DAY,'100']) == 0 and not c.prefs()['auto']
        assert c.main(['tick',c.DAY,'300']) == 0 and c.theme() == c.NIGHT
        assert c.main(['auto',c.DAY,'300']) == 0 and c.theme() == c.DAY
        active.write_text('other')
        assert c.main(['tick',c.NIGHT,'400']) == 0 and c.theme() == 'other'
        assert apply.call_count == 3 and c.prefs()['event'] == 300
print('Isolated theme and preference transactions passed')

with TemporaryDirectory() as temp, patch.object(c,'ROOT',Path(temp)), patch.object(c,'BACKGROUNDS',Path(temp)/'assets'):
    active = c.ROOT/'current/theme.name'
    active.parent.mkdir()
    active.write_text(c.NIGHT)
    for edition in (c.DAY,c.NIGHT):
        for season in [*c.PLATES,'classic']:
            path = c.wallpaper(edition,season)
            path.parent.mkdir(exist_ok=True,parents=True)
            path.touch()
    def run(*cmd,env=None):
        if cmd[:2] == ('theme','set'):
            assert env['OMARCHY_THEME_SKIP_BACKGROUND'] == '1'
            active.write_text(cmd[2])
        else:
            assert cmd[:3] == ('theme','bg','set')
            link = c.ROOT/'current/background'
            link.unlink(missing_ok=True)
            link.symlink_to(cmd[3])
    with patch.object(c,'omarchy',side_effect=run) as apply:
        def check(action,phase,event,calendar,expected):
            assert c.main([action,phase,str(event),calendar]) == 0
            assert (c.ROOT/'current/background').resolve() == c.wallpaper(c.theme(),expected)
        check('tick',c.NIGHT,1,'winter','winter')
        check('tick',c.NIGHT,1,'winter','winter')
        assert apply.call_count == 1
        check('tick',c.DAY,2,'winter','winter')
        assert c.theme()==c.DAY and apply.call_count == 3
        check('autumn',c.DAY,2,'winter','autumn')
        check('tick',c.NIGHT,3,'spring','autumn')
        check('year',c.NIGHT,3,'spring','spring')
        check('night',c.NIGHT,3,'spring','spring')
        check('tick',c.DAY,4,'summer','summer')
        assert c.theme()==c.NIGHT
        check('classic',c.DAY,4,'summer','classic')
        check('auto',c.DAY,4,'summer','classic')
        check('still',c.DAY,4,'summer','classic')
        assert c.prefs()['weather'] is False
        c.wallpaper(c.DAY,'spring').unlink()
        assert c.main(['spring',c.DAY,'4','summer'])==1 and c.prefs()['mode']=='classic'
        active.write_text('other')
        count=apply.call_count
        assert c.main(['winter',c.DAY,'4','summer'])==0 and apply.call_count==count
        assert c.prefs()['mode']=='winter'  # only the picture on the card
        assert c.main(['tick',c.DAY,'9','summer'])==0 and apply.call_count==count
print('Seasonal change, edition pairing, pins, originals and missing asset passed')
# The themes from Omarchy's registry: WebP seasons inside each theme, and perhaps only one of the two.
with TemporaryDirectory() as temp, patch.object(c,'ROOT',Path(temp)/'state'), patch.object(c,'BACKGROUNDS',Path(temp)/'none'), patch.object(c,'THEMES',Path(temp)/'themes'):
    current = c.ROOT/'current'
    current.mkdir(parents=True)
    def add(edition):
        art = c.THEMES/edition/'backgrounds'
        art.mkdir(parents=True)
        (art.parent/'colors.toml').touch()
        night = '-night' if edition == c.NIGHT else ''
        for name in [plate+night for plate in c.PLATES.values()]+['1-the-wakeful-tree' if night else '1-the-long-road']:
            (art/(name+'.webp')).touch()
    def stage(edition):
        (current/'theme.name').write_text(edition)
        (current/'theme').unlink(missing_ok=True)
        (current/'theme').symlink_to(c.THEMES/edition)
    def run(*cmd,env=None):
        if cmd[:2] == ('theme','set'):
            stage(cmd[2])
        else:
            (current/'background').unlink(missing_ok=True)
            (current/'background').symlink_to(cmd[3])
    shown = lambda: (current/'background').resolve().name
    add(c.DAY)
    stage(c.DAY)
    with patch.object(c,'omarchy',side_effect=run) as apply:
        assert c.main(['tick',c.NIGHT,'1','winter']) == 0 and c.theme() == c.DAY
        assert shown() == '8-the-homeward-light.webp' and c.prefs()['event'] == 1
        assert c.main(['tick',c.NIGHT,'1','winter']) == 0 and apply.call_count == 1  # no retry
        assert c.main(['auto',c.NIGHT,'1','winter']) == 0 and c.prefs()['auto'] and c.theme() == c.DAY
        before = c.prefs()
        assert c.main(['night',c.NIGHT,'1','winter']) == 1 and c.prefs() == before
        assert c.main(['classic',c.NIGHT,'1','winter']) == 0 and shown() == '1-the-long-road.webp'
        add(c.NIGHT)
        assert c.main(['tick',c.NIGHT,'2','winter']) == 0 and c.theme() == c.NIGHT
        assert shown() == '1-the-wakeful-tree.webp'
        assert c.main(['autumn',c.NIGHT,'2','winter']) == 0 and shown() == '7-the-hart-night.webp'
print('Registry themes, together and one at a time, passed')
with TemporaryDirectory() as temp, patch.object(c,'ROOT',Path(temp)), patch.object(c,'BACKGROUNDS',Path(temp)/'missing'):
    active = c.ROOT/'current/theme.name'
    active.parent.mkdir()
    active.write_text(c.NIGHT)
    c.save({'auto':False})
    with patch.object(c,'omarchy',side_effect=set_theme) as apply:
        assert c.main(['tick',c.DAY,'100','spring']) == 0
        assert c.prefs()['mode']=='keep' and not apply.called
        c.save({'auto':True})
        with (Path(sandbox.name)/'omarchy-theme-set.lock').open('w') as lock:
            c.fcntl.flock(lock,c.fcntl.LOCK_EX)
            assert c.main(['tick',c.DAY,'100','spring']) == 1 and not apply.called
            assert c.main(['still',c.DAY,'100','spring']) == 0 and not c.prefs()['weather']
        assert c.main(['tick',c.DAY,'100','spring']) == 0 and c.theme()==c.DAY
        assert apply.call_count==1
        with typed('51.5,-0.1'):
            assert c.main(['live',c.DAY,'100','spring'])==0
        assert c.prefs()['liveSky']=='51.5,-0.1'
        assert c.main(['seasonal',c.DAY,'100','spring'])==0 and not c.prefs()['liveSky']
with TemporaryDirectory() as temp, patch.object(c,'ROOT',Path(temp)), patch.object(c,'BACKGROUNDS',Path(temp)/'assets'):
    active = c.ROOT/'current/theme.name'
    active.parent.mkdir()
    active.write_text(c.DAY)
    plate = c.wallpaper(c.NIGHT,'winter')
    plate.parent.mkdir(parents=True)
    plate.touch()
    def wallpaper_fails(*cmd,env=None):
        if cmd[:2] != ('theme','set'):
            raise c.subprocess.CalledProcessError(1,cmd)
        active.write_text(cmd[2])
    with patch.object(c,'omarchy',side_effect=wallpaper_fails):
        try:
            c.main(['night',c.DAY,'100','winter'])
            raise AssertionError('expected the wallpaper step to fail')
        except c.subprocess.CalledProcessError:
            pass
    # The choice survives, and the wallpaper is still due for a retry.
    assert c.theme()==c.NIGHT and c.prefs()['auto'] is False and 'applied' not in c.prefs()
sandbox.cleanup()
print("Manual upgrade, concurrent selection, missing plate, failed wallpaper and live opt-in passed")

# Files another program could have planted are refused, and what they point at survives.
with TemporaryDirectory() as temp, patch.object(c,'ROOT',Path(temp)/'root'):
    c.ROOT.mkdir()
    state, victim = c.ROOT/c.STATE, Path(temp)/'victim'
    assert c.prefs() == {}
    c.save({'auto':False})
    assert state.stat().st_mode & 0o777 == 0o600 and [x.name for x in c.ROOT.iterdir()] == [c.STATE]
    victim.write_text('{"auto":true}')
    state.unlink(); state.symlink_to(victim)
    refused(OSError, c.prefs)
    c.save({'auto':False})
    assert victim.read_text() == '{"auto":true}' and not state.is_symlink() and c.prefs() == {'auto':False}
    state.unlink(); os.link(victim,state); refused(OSError, c.prefs)
    state.unlink(); os.mkfifo(state); refused(OSError, c.prefs)
    state.unlink(); state.write_text(' '*(c.STATE_MAX+1)); refused(ValueError, c.prefs)
    for bad in ('[]','{"auto":1}','{"mode":"../x"}','{"event":1e99}','{"event":true}','{"liveSky":"1.0,2.0\\n"}','{"applied":"<b>"}','['*4000):
        state.write_text(bad)
        refused((ValueError,RecursionError), c.prefs)
    state.write_text('{"live":"51.5,-0.1","saver":false,"later":[1]}')
    assert c.prefs() == {'saver':False}  # 0.6 consent covered less, so ask again
    (c.ROOT/c.LOCK).symlink_to(victim)
    refused(OSError, c.main, ['still',c.DAY,'1'])
    real = Path(temp)/'elsewhere'; real.mkdir(); (real/'theme.name').write_text('x')
    (c.ROOT/'current').symlink_to(real)
    refused(OSError, c.theme)
print('Links, pipes, oversized and malformed state were refused')

with TemporaryDirectory() as temp, patch.object(c,'ROOT',Path(temp)):
    active = c.ROOT/'current/theme.name'
    active.parent.mkdir(); active.write_text('tokyo-night')
    assert c.saver_on({},'tokyo-night') is False and c.saver_on({},c.DAY) is True
    with patch.object(c,'omarchy',side_effect=AssertionError('touched the desktop')):
        for action in ('tick','auto','day','night','year','spring','classic'):
            assert c.main([action,c.NIGHT,'5','winter']) == 0
        assert c.main(['saver',c.NIGHT,'5','winter']) == 0 and c.prefs()['saver'] is True
    out = io.StringIO()
    with patch.object(sys,'stdout',out): assert c.main(['state']) == 0
    assert json.loads(out.getvalue()) == dict(theme='tokyo-night',saver=True,mode='classic')
print('Another theme is left alone, and Vigil waits to be chosen')

with TemporaryDirectory() as temp, patch.object(c,'ROOT',Path(temp)):
    c.save({})
    with typed('51.5,-0.1'): refused(PermissionError, c.main, ['sky'])
    refused(ValueError, c.save, {'liveSky':'99.9,999.9'})
    c.save({'liveSky':'51.5,-0.1','liveSkyConsent':1,'weather':True})
    assert c.main(['leave',c.DAY,'1','winter']) == 0 and c.prefs() == {'liveSky':'','weather':True}
    (c.ROOT/c.STATE).chmod(0o644)
    c.prefs()
    assert (c.ROOT/c.STATE).stat().st_mode & 0o777 == 0o600
    c.save({'liveSky':'51.5,-0.1','liveSkyConsent':1})
    seen = []
    def curl(command, limit, seconds, text):
        assert not any('51.5' in part for part in command)
        seen.append(text)
        return '{"current":{"weather_code":61}}'
    out = io.StringIO()
    with patch.object(c,'capture',curl), patch.object(sys,'stdout',out), typed('51.5,-0.1'): assert c.main(['sky']) == 0
    assert out.getvalue() == 'rain\n'
    assert seen == ['url = "https://api.open-meteo.com/v1/forecast?latitude=51.5&longitude=-0.1&current=weather_code"\n']
    for bad in ('51.5,-0.2','51.5,-0.1"','','x'*300):
        with typed(bad): refused((OSError,ValueError), c.main, ['sky'])
    with typed('51.5'): refused(ValueError, c.main, ['live',c.DAY,'1','winter'])
for code, kind in [(0,'clear'),(3,'cloud'),(45,'mist'),(61,'rain'),(85,'snow'),(None,'none'),('<img>','none'),(True,'none'),(7,'none')]:
    assert c.condition(json.dumps({'current':{'weather_code':code}})) == kind
assert c.condition('bad') == c.condition('[]') == c.condition('['*30000) == 'none'
print('Weather needs consent, and coordinates stay out of the process list')


# A prior release could chmod a group-writable legacy grant to 0600. Even
# an owner-only old grant therefore needs fresh consent; other choices stay.
with TemporaryDirectory() as temp, patch.object(c,'ROOT',Path(temp)):
    state = c.ROOT/c.STATE
    for mode in (0o600, 0o644):
        state.write_text('{"auto":false,"liveSky":"51.5,-0.1","weather":true}')
        state.chmod(mode)
        assert c.prefs() == {'auto':False,'weather':True,'liveSky':''}
        assert state.stat().st_mode & 0o777 == 0o600
        with patch.object(c,'capture',side_effect=AssertionError('network used')) as request:
            with typed('51.5,-0.1'): refused(PermissionError,c.main,['sky'])
            assert not request.called

    # Do not read, chmod or accept even a forged current marker in a
    # group-writable file. The UI should see no consent and permit a fresh one.
    active = c.ROOT/'current/theme.name'
    active.parent.mkdir(); active.write_text('other')
    forged = '{"auto":false,"liveSky":"51.5,-0.1","liveSkyConsent":1}'
    for mode in (0o660, 0o666):
        state.write_text(forged); state.chmod(mode)
        with patch.object(c,'capture',side_effect=AssertionError('network used')) as request:
            out = io.StringIO()
            with patch.object(sys,'stdout',out): assert c.main(['state']) == 0
            assert 'liveSky' not in json.loads(out.getvalue())
            with typed('51.5,-0.1'): refused(PermissionError,c.main,['sky'])
            assert not request.called
        assert state.read_text() == forged and state.stat().st_mode & 0o777 == mode
    with typed('51.5,-0.1'): assert c.main(['live',c.DAY,'1','winter']) == 0
    assert state.stat().st_mode & 0o777 == 0o600
    assert c.prefs() == {'weather':True,'liveSky':'51.5,-0.1','liveSkyConsent':1}
    out = io.StringIO()
    with patch.object(sys,'stdout',out): assert c.main(['state']) == 0
    assert json.loads(out.getvalue())['liveSky'] == '51.5,-0.1'
    with patch.object(c,'capture',return_value='{"current":{"weather_code":61}}') as request, typed('51.5,-0.1'), patch.object(sys,'stdout',io.StringIO()):
        assert c.main(['sky']) == 0 and request.call_count == 1
    assert c.main(['seasonal',c.DAY,'1','winter']) == 0
    assert 'liveSkyConsent' not in c.prefs() and c.prefs()['liveSky'] == ''
    with patch.object(c,'capture',side_effect=AssertionError('network used')), typed('51.5,-0.1'):
        refused(PermissionError,c.main,['sky'])

# A group-writable state directory or ancestor can replace files, even 0600
# ones. Refuse both reads and fresh writes until the path is trusted again.
with TemporaryDirectory() as temp, patch.object(c,'HOME',Path(temp)), patch.object(c,'ROOT',Path(temp)/'a'/'b'):
    c.ROOT.mkdir(parents=True)
    c.save({'weather':True,'liveSky':'51.5,-0.1','liveSkyConsent':1})
    for folder in (c.HOME,c.ROOT.parent,c.ROOT):
        mode = folder.stat().st_mode & 0o777
        folder.chmod(mode | 0o020)
        with patch.object(c,'capture',side_effect=AssertionError('network used')) as request, typed('51.5,-0.1'):
            refused(PermissionError,c.main,['sky'])
            assert not request.called
        with typed('51.5,-0.1'): refused(PermissionError,c.main,['live',c.DAY,'1','winter'])
        folder.chmod(mode)
    assert c.prefs()['liveSky'] == '51.5,-0.1'
print('Unsafe legacy weather grants require fresh consent; trusted directories and reloads passed')

assert c.capture(['/usr/bin/cat'],100,2,'hello') == 'hello'
refused(ValueError, c.capture, ['/usr/bin/yes'], 1000, 2)
refused(subprocess.CalledProcessError, c.capture, ['/usr/bin/false'], 10, 2)
start = time.monotonic()
refused(TimeoutError, c.capture, ['/usr/bin/sh','-c','sleep 47 & sleep 47'], 10, .3)
assert time.monotonic()-start < 4
assert subprocess.run(['pgrep','-f','^sleep 47$']).returncode == 1

# Cancelling the helper, as the widget does, takes its request down with it.
code = "import sys; sys.path.insert(0,%r); import control as c, signal; signal.signal(signal.SIGTERM,c.interrupted); c.capture(['/usr/bin/sleep','53'],10,20)" % str(Path(c.__file__).parent)
child = subprocess.Popen([sys.executable,'-B','-c',code])
for _ in range(50):
    if subprocess.run(['pgrep','-fx','/usr/bin/sleep 53'],stdout=subprocess.DEVNULL).returncode == 0: break
    time.sleep(.1)
else: raise AssertionError('never started')
child.terminate()
assert child.wait(5) == 143 and subprocess.run(['pgrep','-fx','/usr/bin/sleep 53']).returncode == 1
print('Output limits, deadlines and clean-up of child processes passed')

script = str(Path(c.__file__))
def helper(action, text):
    return subprocess.run(['/usr/bin/python3','-I','-S','-B',script,action],input=text,capture_output=True,text=True)
assert json.loads(helper('locate','Tokyo\n').stdout)['place'] == 'Tokyo'
assert json.loads(helper('locate','51.5, -0.13\n').stdout) == dict(latitude=51.5,longitude=-0.13,place='')
assert helper('locate','Nowhere at all\n').returncode == 3 and helper('locate','x'*200+'\n').returncode == 3
assert helper('locate','x'*400+'\n').returncode == 1
print('Offline city lookup passed')
