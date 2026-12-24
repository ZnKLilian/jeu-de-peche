"""Filets de salive, communs à la Gueule et au Gésier."""
import numpy as np
from atelier import Shape, ribbon, spline
from kit import leaf_colors


def drool(seed):
    q = Shape(); rnd = np.random.default_rng(seed)
    for k in range(9):
        x, z = rnd.uniform(-0.5, 0.5), rnd.normal() * 0.1; L = rnd.uniform(0.6, 2.6); m = 9; u = np.linspace(0, 1, m)
        ribbon(q, spline([[x, 0.06, z], [x + rnd.normal() * 0.03, -L * 0.5, z], [x + rnd.normal() * 0.05, -L, z]], m), 0.030 * (0.25 + (2 * u - 1) ** 4) * (1 - 0.5 * u), leaf_colors(m, 'a85a50', 'c98a7c', 'e8c0b0', 0.7), [0, 0, 1], 0.1)
    return q
