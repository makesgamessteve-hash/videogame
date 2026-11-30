# Snow Globe: a cart that comes from a mod. Press A to shake the globe!
flakes = []

def rnd(n):
    return randint(0, n - 1)

for i in range(60):
    flakes.append([rnd(240), rnd(135)])

def update():
    for f in flakes:
        f[1] = f[1] + 1
        if btnp(A):
            f[1] = rnd(135)
        if f[1] > 134:
            f[0] = rnd(240)
            f[1] = 0

def draw():
    cls(1)
    for f in flakes:
        circfill(f[0], f[1], 1, 7)
    text("SNOW GLOBE", 80, 60, 12)
