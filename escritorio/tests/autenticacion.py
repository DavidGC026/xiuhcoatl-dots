"""Pruebas del tema de Polkit sin tocar el agente ni el perfil del usuario."""

import importlib
import os
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))


class Autenticacion(unittest.TestCase):
    def setUp(self):
        temp = self.enterContext(tempfile.TemporaryDirectory())
        self.enterContext(mock.patch.dict(os.environ, HOME=temp, XIUH_LAB="1"))
        import instalar

        m = self.m = importlib.reload(instalar)
        self.assertEqual(m.HOME, Path(temp))
        self.assertTrue(m.LAB)
        self.reloaded = self.enterContext(mock.patch.object(m, "reload"))
        self.enterContext(mock.patch.object(m, "keyboard_layout", return_value="latam"))
        self.clients = []
        self.enterContext(mock.patch.object(m, "hypr", side_effect=lambda key: self.clients if key == "clients" else []))
        self.run = self.enterContext(mock.patch.object(m, "run", side_effect=AssertionError("Acceso a la sesión")))
        rules = m.HYPR / "xiuhcoatl/rules.lua"
        m.write(rules, (m.SRC / "hypr/rules.lua").read_bytes())
        self.old = {"files": {m.relative(rules): m.fingerprint(rules)}, "original": "respaldo-inicial"}
        m.write_json(m.STATUS, self.old)

    def test_activar_repetir_y_quitar(self):
        m = self.m
        m.authentication(m.current(), True)
        m.check_managed(m.current())
        self.assertTrue(m.auth_enabled(m.current()))
        self.assertEqual(m.AUTH_UNIT.read_text().splitlines()[-1],
                         'Environment="XDG_CONFIG_HOME=%h/.config/xiuhcoatl/autenticacion"')
        self.assertFalse((m.HYPR / "hyprtoolkit.conf").exists())
        m.authentication(m.current(), True)
        self.reloaded.assert_called_once()
        m.authentication(m.current(), False)
        self.assertEqual(m.current(), self.old)
        self.assertTrue(all(not p.exists() for p in m.AUTH_FILES))
        self.run.assert_not_called()

    def test_autorizacion_pendiente(self):
        self.clients.append({"class": "hyprpolkitagent"})
        with self.assertRaisesRegex(RuntimeError, "autorización en curso"):
            self.m.authentication(self.old, True)
        self.reloaded.assert_not_called()
        self.assertFalse(self.m.AUTH_UNIT.exists())

    def test_nueva_autorizacion_durante_el_cambio(self):
        self.reloaded.side_effect = lambda *args: self.clients.append({"class": "hyprpolkitagent"})
        with mock.patch.object(self.m, "reload_agent") as service:
            with self.assertRaisesRegex(RuntimeError, "autorización en curso"):
                self.m.authentication(self.old, True)
            service.assert_not_called()
        self.assertEqual(self.m.current(), self.old)
        self.assertFalse(self.m.AUTH_UNIT.exists())

    def test_respetar_configuracion_existente(self):
        m = self.m
        for path in (m.HYPR / "hyprtoolkit.conf", m.AUTH_UNIT, m.AUTH_FILES[1]):
            m.write(path, b"# personal")
            with self.assertRaises(RuntimeError):
                m.authentication(m.current(), True)
            self.assertEqual(path.read_bytes(), b"# personal")
            path.unlink()
        self.reloaded.assert_not_called()

    def test_respetar_modificacion_manual(self):
        m = self.m
        m.authentication(self.old, True)
        m.write(m.AUTH_FILES[0], b"# personal")
        with self.assertRaisesRegex(RuntimeError, "cambios locales"):
            m.authentication(m.current(), False)
        self.assertEqual(m.AUTH_FILES[0].read_bytes(), b"# personal")

    def test_fallo_del_servicio_restaura_ambos_sentidos(self):
        m = self.m
        for enable in (True, False):
            expected = m.current()
            with mock.patch.object(m, "reload_agent", side_effect=[RuntimeError("servicio"), None]) as restart:
                with self.assertRaisesRegex(RuntimeError, "servicio"):
                    m.authentication(expected, enable)
                self.assertEqual(restart.call_count, 2)
            self.assertEqual(m.current(), expected)
            m.check_managed(m.current())
            self.assertTrue(all(p.exists() == (not enable) for p in m.AUTH_FILES))
            if enable:
                m.authentication(expected, True)


if __name__ == "__main__":
    unittest.main()
