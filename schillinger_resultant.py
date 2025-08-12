#!/usr/bin/env python3
"""
Schillinger resultant + underlined (second minor offset by one major period)
Interactive CLI: enter two generators (ints or floats), script picks major/minor,
prints normal resultant and (optionally) underlined resultant and their sums.
"""

from math import gcd
from fractions import Fraction

def lcm(a, b):
    return a * b // gcd(a, b)

def parse_number(s):
    s = s.strip()
    try:
        return int(s)
    except ValueError:
        return float(s)

def rationalize_generators(a, b, max_den=2000):
    """
    If a or b are floats, approximate with Fractions and clear denominators so
    the pair becomes integer periods proportional to the inputs.
    Returns (P, Q) with P >= Q (major, minor).
    """
    if not (isinstance(a, int) and isinstance(b, int)):
        fa = Fraction(a).limit_denominator(max_den)
        fb = Fraction(b).limit_denominator(max_den)
        den_lcm = lcm(fa.denominator, fb.denominator)
        Pa = fa.numerator * (den_lcm // fa.denominator)
        Pb = fb.numerator * (den_lcm // fb.denominator)
        P, Q = max(Pa, Pb), min(Pa, Pb)
    else:
        P, Q = max(a, b), min(a, b)
    return int(P), int(Q)

def schillinger_resultant(P, Q):
    """
    Standard cyclic resultant using periods P (major) and Q (minor).
    Events at multiples of P and Q within [0, L), where L = lcm(P,Q).
    Returns list of cyclic gaps that sum to L.
    """
    L = lcm(P, Q)
    events = set()
    # major events: 0, P, 2P, ... < L
    for k in range(0, L // P):
        events.add(k * P)
    # minor events: 0, Q, 2Q, ... < L
    for m in range(0, L // Q):
        events.add(m * Q)
    events = sorted(events)
    if not events:
        return []
    n = len(events)
    gaps = [((events[(i+1) % n] - events[i]) % L) for i in range(n)]
    return gaps

def schillinger_underlined(P, Q):
    """
    Underlined variant: add a second minor that STARTS at offset = P (one major period).
    First minor runs for its first cycle only (0 .. L), then stops.
    Second minor runs from offset .. offset+L.
    Major events run from 0 .. offset+L.
    We return linear gaps between consecutive events covering [0, offset+L].
    """
    L = lcm(P, Q)
    offset = P
    end_time = offset + L
    events = set()

    # major events up to end_time inclusive
    k = 0
    while k * P <= end_time:
        events.add(k * P)
        k += 1

    # first minor events up to L inclusive (one full minor cycle)
    m = 0
    while m * Q <= L:
        events.add(m * Q)
        m += 1

    # second minor from offset up to end_time inclusive
    m = 0
    while offset + m * Q <= end_time:
        events.add(offset + m * Q)
        m += 1

    events = sorted(t for t in events if 0 <= t <= end_time)
    # linear gaps between consecutive events
    if len(events) < 2:
        return [], events, end_time
    gaps = [events[i+1] - events[i] for i in range(len(events)-1)]
    return gaps, events, end_time

def pretty(lst):
    return "[" + ", ".join(str(x) for x in lst) + "]"

def main():
    print("Schillinger resultant + underlined (second minor offset by one major period)\n")
    a = parse_number(input("Enter first generator (int or float): "))
    b = parse_number(input("Enter second generator (int or float): "))
    P, Q = rationalize_generators(a, b)
    print(f"\nGenerators chosen (major:minor) = {P}:{Q}")

    want_underlined = input("Include underlined result (y/n)? ").strip().lower().startswith("y")

    # Normal resultant
    normal = schillinger_resultant(P, Q)
    print("\nStandard resultant (cyclic, sums to lcm):")
    print("  pattern:", pretty(normal))
    print("  sum:    ", sum(normal))

    # Underlined resultant (if requested)
    if want_underlined:
        gaps, events, end_time = schillinger_underlined(P, Q)
        print("\nUnderlined resultant (linear across [0, P+LCM]):")
        print("  events:", events)
        print("  pattern:", pretty(gaps))
        print("  sum:    ", sum(gaps), f"(end_time = {end_time})")

if __name__ == "__main__":
    main()

