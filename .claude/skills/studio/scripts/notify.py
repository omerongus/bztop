"""Tells the owner on the desktop that somebody needs them.

Only while no page of the studio is in front: whoever looks at it sees it.
"""
import shutil
import subprocess
import threading
import webbrowser

LONGEST = 140                                   # characters of the text
PATIENCE = 3600                                 # seconds a click is waited for


class Desktop:
    def __init__(self, address=''):
        self.address = address                  # of the page; '' is silent
        self.pages = {}                         # page -> is it in front?

    def looking(self, page, front):
        self.pages[page] = front

    def gone(self, page):
        self.pages.pop(page, None)

    def tell(self, title, text='', where=''):
        """where: the conversation that a click opens."""
        if not self.address or any(self.pages.values()):
            return
        text = ' '.join(text.split())
        if len(text) > LONGEST:
            text = text[:LONGEST - 1] + '…'
        threading.Thread(target=self.show, daemon=True, args=(
            title, text, f'{self.address}#{where}')).start()

    @staticmethod
    def show(title, text, link):
        if not shutil.which('notify-send'):
            return
        try:
            done = subprocess.run(
                ['notify-send', '--app-name=BZTOP Studio',
                 '--action=open=Open', '--', title, text],
                capture_output=True, text=True, timeout=PATIENCE)
        except subprocess.TimeoutExpired:
            return
        if done.stdout.strip() == 'open':
            webbrowser.open(link)
