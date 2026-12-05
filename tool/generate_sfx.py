"""Render the game's short UI and match sounds as original synthesized WAVs."""

from math import pi, sin
from pathlib import Path
from struct import pack
from wave import open as open_wave


RATE = 22050
# Each voice: start time, duration, start frequency, end frequency and gain.
CUES = {
    'move': [(0, .065, 215, 160, .27)],
    'move_right': [(0, .065, 250, 310, .27)],
    'rotate': [(0, .105, 355, 520, .32), (.042, .07, 600, 550, .13)],
    'soft': [(0, .055, 180, 110, .25)],
    'hard': [(0, .15, 155, 56, .57), (.02, .075, 285, 95, .16)],
    'lock': [(0, .09, 188, 84, .42)],
    'clear1': [(0, .12, 430, 580, .34)],
    'clear2': [(0, .13, 430, 535, .30), (.07, .14, 635, 735, .27)],
    'clear3': [(0, .14, 390, 490, .31), (.06, .14, 580, 675, .29), (.12, .22, 740, 900, .24)],
    'clear4': [(0, .17, 115, 68, .42), (0, .15, 360, 510, .30), (.07, .19, 570, 735, .29), (.14, .28, 840, 1050, .26)],
    'attack': [(0, .22, 395, 110, .38), (.04, .18, 180, 87, .27)],
    'item_cast': [(0, .20, 450, 810, .34), (.09, .17, 850, 620, .20)],
    'item_hit': [(0, .20, 190, 70, .46), (.045, .13, 400, 253, .23)],
    'item_blocked': [(0, .25, 670, 470, .31), (0, .19, 905, 760, .19)],
    'start': [(0, .14, 410, 435, .33), (.10, .22, 575, 625, .29)],
    'win': [(0, .17, 490, 509, .32), (.11, .19, 630, 650, .27), (.24, .27, 826, 840, .28)],
    'lose': [(0, .24, 430, 270, .33), (.14, .26, 226, 138, .31)],
}


def render(voices):
    samples = [0.0] * (round(max(start + duration for start, duration, *_ in voices) * RATE) + 1)
    for start, duration, beginning, ending, gain in voices:
        offset = round(start * RATE)
        phase = 0.0
        for index in range(round(duration * RATE)):
            progress = index / (duration * RATE)
            frequency = beginning + (ending - beginning) * progress
            phase += 2 * pi * frequency / RATE
            envelope = min(1.0, progress * 12) * (1 - progress) ** 1.8
            tone = .84 * sin(phase) + .12 * sin(2 * phase) + .04 * sin(3 * phase)
            samples[offset + index] += tone * envelope * gain
    return b''.join(pack('<h', round(max(-1, min(1, sample)) * 32767)) for sample in samples)


if __name__ == '__main__':
    directory = Path(__file__).resolve().parents[1] / 'assets' / 'sfx'
    for name, voices in CUES.items():
        with open_wave(str(directory / f'{name}.wav'), 'wb') as wav:
            wav.setparams((1, 2, RATE, 0, 'NONE', 'not compressed'))
            wav.writeframes(render(voices))
