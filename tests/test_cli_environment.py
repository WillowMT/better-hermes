import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]

class CliEnvironmentTests(unittest.TestCase):
    def test_pinned_shared_clis_are_installed_into_system_prefix(self):
        text = (ROOT / 'Dockerfile').read_text()
        self.assertIn('ARG TERMIX_CLI_VERSION=1.4.0', text)
        self.assertIn('ARG DOKPLOY_CLI_VERSION=0.30.7', text)
        self.assertIn('"@termix-ssh/cli@${TERMIX_CLI_VERSION}"', text)
        self.assertIn('"@dokploy/cli@${DOKPLOY_CLI_VERSION}"', text)
        self.assertIn('npm install -g --prefix /usr/local', text)
        self.assertIn('termix --version', text)
        self.assertIn('dokploy --help', text)
        self.assertNotIn('ENV PATH="${PATH}:/opt/data/home/', text)

if __name__ == '__main__':
    unittest.main()
