import sys
import os
from pathlib import Path
from unittest.mock import patch
from tempfile import TemporaryDirectory
sys.path.insert(0,str(Path(__file__).parent/'tonydeagle.thornmere'))
import control as c
sandbox = TemporaryDirectory()
os.environ['XDG_RUNTIME_DIR'] = sandbox.name
p={}
assert c.decide(p,'tick','other',c.DAY,1) is None and not p
assert c.decide(p,'tick',c.NIGHT,c.DAY,1)==c.DAY
assert c.decide(p,'tick',c.NIGHT,c.DAY,1) is None
assert c.decide(p,'tick',c.DAY,c.NIGHT,2)==c.NIGHT
assert c.decide(p,'day',c.NIGHT,c.NIGHT,2)==c.DAY
assert c.decide(p,'tick',c.DAY,c.NIGHT,4) is None
assert c.decide(p,'auto',c.DAY,c.NIGHT,4)==c.NIGHT
assert c.decide(p,'saver',c.NIGHT,c.NIGHT,4) is None and not p['saver']
with TemporaryDirectory() as temp, patch.object(c,'ROOT',Path(temp)), patch.object(c,'STATE',Path(temp)/'state'), patch.object(c,'theme',return_value=c.NIGHT):
    idle=dict(enabled=True,inIdleCycle=False,screensaver=1800,lock=1800)
    def allow(locked=False,**changes):
        with patch.object(c,'ipc',side_effect=[str(locked).lower(),c.json.dumps(idle|changes)]):
            return c.allowed()
    assert allow()
    assert not any([allow(locked=True),allow(enabled=False),allow(inIdleCycle=True),allow(lock=120),allow(screensaver=0)])
    assert not allow(stayAwake=True) and not allow(appInhibitors=[{"app":"video"}])
    with patch.object(c,'ipc',side_effect=c.subprocess.TimeoutExpired("omarchy-shell",2)):
        assert c.main(["preview-check"]) == 1
    c.save(p)
    assert not allow()
    c.save({})
    (c.ROOT/'toggles').mkdir()
    (c.ROOT/'toggles/screensaver-off').touch()
    assert not allow()
print('Theme ownership, manual overrides, duplicate ticks, saver and idle guards passed')

# Run real state transactions with an isolated theme file and no desktop calls.
with TemporaryDirectory() as temp, patch.object(c, 'ROOT', Path(temp)), patch.object(c, 'STATE', Path(temp)/'state'):
    active = c.ROOT / 'current/theme.name'
    active.parent.mkdir()
    active.write_text(c.NIGHT)
    def set_theme(cmd, check):
        assert check and cmd[:3] == ['omarchy', 'theme', 'set']
        active.write_text(cmd[3])
    with patch.object(c.subprocess, 'run', side_effect=set_theme) as apply:
        assert c.main(['tick',c.DAY,'100']) == 0 and c.theme() == c.DAY
        assert c.main(['tick',c.DAY,'100']) == 0 and apply.call_count == 1
        assert c.main(['night',c.DAY,'100']) == 0 and not c.prefs()['auto']
        assert c.main(['tick',c.DAY,'300']) == 0 and c.theme() == c.NIGHT
        assert c.main(['auto',c.DAY,'300']) == 0 and c.theme() == c.DAY
        active.write_text('other')
        assert c.main(['tick',c.NIGHT,'400']) == 0 and c.theme() == 'other'
        assert apply.call_count == 3 and c.prefs()['event'] == 300
print('Isolated theme and preference transactions passed')

with TemporaryDirectory() as temp, patch.object(c,'ROOT',Path(temp)), patch.object(c,'STATE',Path(temp)/'state'), patch.object(c,'BACKGROUNDS',Path(temp)/'assets'):
    active = c.ROOT/'current/theme.name'
    active.parent.mkdir()
    active.write_text(c.NIGHT)
    for edition in (c.DAY,c.NIGHT):
        for season in [*c.PLATES,'classic']:
            path = c.wallpaper(edition,season)
            path.parent.mkdir(exist_ok=True,parents=True)
            path.touch()
    def run(cmd,check,env=None):
        assert check
        if cmd[:3] == ['omarchy','theme','set']:
            assert env['OMARCHY_THEME_SKIP_BACKGROUND'] == '1'
            active.write_text(cmd[3])
        else:
            assert cmd[:4] == ['omarchy','theme','bg','set']
            link = c.ROOT/'current/background'
            link.unlink(missing_ok=True)
            link.symlink_to(cmd[4])
    with patch.object(c.subprocess,'run',side_effect=run) as apply:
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
        assert c.main(['year',c.DAY,'4','summer'])==0 and apply.call_count==count
print('Seasonal change, edition pairing, pins, originals and missing asset passed')
with TemporaryDirectory() as temp, patch.object(c,'ROOT',Path(temp)), patch.object(c,'STATE',Path(temp)/'state'), patch.object(c,'BACKGROUNDS',Path(temp)/'missing'):
    active = c.ROOT/'current/theme.name'
    active.parent.mkdir()
    active.write_text(c.NIGHT)
    c.save({'auto':False})
    with patch.object(c.subprocess,'run',side_effect=set_theme) as apply:
        assert c.main(['tick',c.DAY,'100','spring']) == 0
        assert c.prefs()['mode']=='keep' and not apply.called
        c.save({'auto':True})
        with (Path(sandbox.name)/'omarchy-theme-set.lock').open('w') as lock:
            c.fcntl.flock(lock,c.fcntl.LOCK_EX)
            assert c.main(['tick',c.DAY,'100','spring']) == 1 and not apply.called
            assert c.main(['still',c.DAY,'100','spring']) == 0 and not c.prefs()['weather']
        assert c.main(['tick',c.DAY,'100','spring']) == 0 and c.theme()==c.DAY
        assert apply.call_count==1
        assert c.main(['live',c.DAY,'100','spring','51.5,-0.1'])==0
        assert c.prefs()['live']=='51.5,-0.1'
        assert c.main(['seasonal',c.DAY,'100','spring'])==0 and not c.prefs()['live']
with TemporaryDirectory() as temp, patch.object(c,'ROOT',Path(temp)), patch.object(c,'STATE',Path(temp)/'state'), patch.object(c,'BACKGROUNDS',Path(temp)/'assets'):
    active = c.ROOT/'current/theme.name'
    active.parent.mkdir()
    active.write_text(c.DAY)
    plate = c.wallpaper(c.NIGHT,'winter')
    plate.parent.mkdir(parents=True)
    plate.touch()
    def wallpaper_fails(cmd,check,env=None):
        if cmd[:3] != ['omarchy','theme','set']:
            raise c.subprocess.CalledProcessError(1,cmd)
        active.write_text(cmd[3])
    with patch.object(c.subprocess,'run',side_effect=wallpaper_fails):
        try:
            c.main(['night',c.DAY,'100','winter'])
            raise AssertionError('expected the wallpaper step to fail')
        except c.subprocess.CalledProcessError:
            pass
    # The choice survives, and the wallpaper is still due for a retry.
    assert c.theme()==c.NIGHT and c.prefs()['auto'] is False and 'applied' not in c.prefs()
sandbox.cleanup()
print("Manual upgrade, concurrent selection, missing plate, failed wallpaper and live opt-in passed")
