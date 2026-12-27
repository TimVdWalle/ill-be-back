"""Behavior checks for the zsh commit-message hook."""

import os
from pathlib import Path
import subprocess
import tempfile
import unittest


HOOK = Path(__file__).resolve().parent / "prepare-commit-msg"


class CommitHookTests(unittest.TestCase):
    def transform(self, message):
        with tempfile.TemporaryDirectory(prefix="commit hook ") as directory:
            path = Path(directory) / "commit message"
            path.write_text(message, encoding="utf-8")
            result = subprocess.run(
                [str(HOOK), str(path), "message"],
                capture_output=True,
                env={**os.environ, "LC_ALL": "en_US.UTF-8"},
            )
            self.assertEqual(result.returncode, 0)
            self.assertEqual(result.stderr, b"")
            return path.read_text(encoding="utf-8")

    def test_supported_verbs(self):
        cases = {
            "Add": "✨ Add",
            "Clean": "🧹 Clean",
            "Configure": "⚙️ Configure",
            "Correct": "✏️ Correct",
            "Correcttypo": "✏️ Correct typo",
            "Correct_typo": "✏️ Correct typo",
            "Deploy": "🚀 Deploy",
            "Document": "📝 Document",
            "Downgrade": "⬇️ Downgrade",
            "Experiment": "🧪 Experiment",
            "Expand": "📈 Expand",
            "Fix": "🕸️ Fix",
            "Fixbug": "🕸️ Fix",
            "Fix_bug": "🕸️ Fix",
            "Hotfix": "🚑 Hotfix",
            "Localize": "🌍 Localize",
            "Move": "🚚 Move",
            "Optimize": "⚡️ Optimize",
            "Refactor": "🔨 Refactor",
            "Remove": "🔥 Remove",
            "Revert": "⏪ Revert",
            "Secure": "🔒 Secure",
            "Style": "💅 Style",
            "Test": "🧪 Test",
            "Update": "🌟 Update",
            "Updateui": "🎨 Update UI",
            "Update_ui": "🎨 Update UI",
            "Update_comment": "💡 Update comment",
            "Updatecomment": "💡 Update comment",
            "Update_copy": "💬 Update copy",
            "Updatecopy": "💬 Update copy",
            "Upgrade": "⬆️ Upgrade",
            "Tag": "🔖 Tag",
        }
        for verb, expected in cases.items():
            with self.subTest(verb=verb):
                self.assertEqual(
                    self.transform(f"{verb} example\n\nBody stays intact.\n"),
                    f"{expected} example\n\nBody stays intact.\n",
                )

    def test_any_letter_case(self):
        self.assertEqual(self.transform("add example\n"), "✨ Add example\n")
        self.assertEqual(self.transform("FIX example\n"), "🕸️ Fix example\n")

    def test_tab_separator_preserves_description_and_body(self):
        self.assertEqual(
            self.transform("Add\tuseful description\n\nBody stays intact.\n"),
            "✨ Add useful description\n\nBody stays intact.\n",
        )

    def test_leading_spaces_do_not_duplicate_verb(self):
        self.assertEqual(
            self.transform("  Add useful description\n\nBody stays intact.\n"),
            "✨ Add useful description\n\nBody stays intact.\n",
        )

    def test_existing_emoji_prefix_has_no_warning(self):
        message = "✨ Add café 🎯\n\nBody stays intact.\n"
        self.assertEqual(self.transform(message), message)

    def test_unsupported_verb_is_unchanged(self):
        message = "docs: example\n"
        self.assertEqual(self.transform(message), message)

    def test_unicode_description_is_preserved(self):
        self.assertEqual(
            self.transform("Add café 🎯\n"), "✨ Add café 🎯\n"
        )


if __name__ == "__main__":
    unittest.main()
