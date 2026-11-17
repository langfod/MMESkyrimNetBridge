"""Exercise production startup against callbacks which end or replace its session."""
from pathlib import Path
from types import SimpleNamespace as NS
import re
import unittest
from test_tentacle_tiers import translate

ROOT = Path(__file__).resolve().parents[1]
SOURCE = (ROOT / 'Source/Scripts/MMEDebug.psc').read_text()

class StartupIdentity(unittest.TestCase):
    def run_startup(self, end_at=None, replace=False):
        calls = []
        ns = dict(ActiveEndHandling=False, ActiveCleanupRunning=False, ActiveSession=True, ActiveSessionID=1, ActiveThreadID=2,
                  ActiveMilkSource='source', ActiveDrinker='drinker',
                  ActiveStartupConfirmed=False, ActiveStartupConfirming=False,
                  ActiveSemanticIntent='', ActiveSceneID='scene')
        def boundary(name, value=None):
            calls.append(name)
            if name == end_at:
                ns.update(ActiveSession=replace, ActiveSessionID=99 if replace else 0,
                          ActiveThreadID=99 if replace else -1,
                          ActiveMilkSource='new' if replace else None,
                          ActiveDrinker='other' if replace else None,
                          ActiveStartupConfirming=replace)
            return value
        ns.update(MMEOStimIntegration=NS(
            IsThreadRunning=lambda *a: boundary('running', True),
            IsThreadInAutoMode=lambda *a: boundary('auto', False),
            OwnsManualThreadForActors=lambda *a: boundary('ownership', True),
            GetThreadScene=lambda *a: boundary('scene', 'scene')),
            PublishAPIStarted=lambda: boundary('publish'),
            MMEActorPromptState=NS(Refresh=lambda actor: boundary(actor)),
            TraceOStimPromptSnapshot=lambda *a: None,
            TraceActive=lambda *a: None,
            StartConfirmedOStimSidecar=lambda: boundary('sidecar'),
            MMELog=NS(MasterDiagnostic=lambda *a: None))
        globals_line = '    global ' + ','.join(k for k in ns if k.startswith('Active'))
        src = re.sub(r'(?m)^([ \t]*)TraceActive\([^\n]+', r'\1Noop()', SOURCE)
        src = re.sub(r'(?m)^([ \t]*)MMELog\.[^\n]+', r'\1Noop()', src)
        ns['Noop'] = lambda: None
        for name, args in [('StartupIdentityMatches', 'sessionID, threadID, milkSource, drinker'),
                           ('TryConfirmOStimStartup', 'confirmationSource')]:
            lines = translate(name, args, src).splitlines()
            lines.insert(1, globals_line)
            exec('\n'.join(lines), ns)
        result = ns['TryConfirmOStimStartup']('test')
        return result, calls, ns

    def test_valid_start_reaches_sidecar(self):
        result, calls, ns = self.run_startup()
        self.assertTrue(result)
        self.assertEqual(calls.count('sidecar'), 1)
        self.assertFalse(ns['ActiveStartupConfirming'])

    def test_every_callback_boundary_discards_stale_start(self):
        for name in ('running', 'auto', 'ownership', 'publish', 'source', 'drinker', 'scene'):
            with self.subTest(boundary=name):
                result, calls, ns = self.run_startup(name)
                self.assertFalse(result)
                self.assertNotIn('sidecar', calls)

    def test_terminal_callback_excludes_watchdog(self):
        calls = []
        ns = {'ActiveSession': True, 'ActiveEndHandling': True,
              'BFWatchdog': lambda: calls.append('watchdog')}
        src = re.sub(r'(?m)^([ \t]*)TraceActive\([^\n]+', r'\1Noop()', SOURCE)
        ns['Noop'] = lambda: None
        exec(translate('HandleWatchdogUpdate', '', src), ns)
        ns['HandleWatchdogUpdate']()
        self.assertEqual(calls, [])

    def test_cleanup_is_idempotent_during_reentrant_terminal_publication(self):
        calls = []
        ns = {'ActiveSession': True, 'ActiveSessionID': 1,
              'ActiveCleanupRunning': False, 'TraceActive': lambda *a: None,
              'UnregisterSessionEvents': lambda: calls.append('unregister'),
              'ClearSessionState': lambda: ns.update(ActiveSession=False)}
        def publish(*args):
            calls.append('terminal')
            ns['EndSession']('duplicate', False)
        ns['PublishAPITerminal'] = publish
        lines = translate('EndSession', 'reason="completed", completedNormally=False', SOURCE).splitlines()
        lines.insert(1, '    global ActiveCleanupRunning')
        exec('\n'.join(lines), ns)
        ns['EndSession']('normal', True)
        ns['EndSession']('late', False)
        self.assertEqual(calls, ['terminal', 'unregister'])

    def test_old_callback_does_not_clear_replacement_guard(self):
        result, calls, ns = self.run_startup('publish', replace=True)
        self.assertFalse(result)
        self.assertNotIn('sidecar', calls)
        self.assertEqual(ns['ActiveSessionID'], 99)
        self.assertTrue(ns['ActiveStartupConfirming'])

if __name__ == '__main__':
    unittest.main()
