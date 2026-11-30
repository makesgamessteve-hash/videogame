# Game Design

Every good game has four things: levels, enemies, a boss, and loot or upgrades. The KITE-16 checks that your cart has all four before the lightning can pull you in.

## Levels

A level is made of rows of letters in the Level app. # can be a wall, P is where you start, X is the exit. Make the first level easy and the last one hard.

## Enemies

Enemies make a game exciting. Give them hp (how many hits they take), speed and power (how much they hurt). A slow enemy with lots of hp feels very different from a fast weak one!

## The boss

The boss guards the exit. The player must defeat it first. Make it bigger, give it more hp, and give it a name!

## Loot and upgrades

Coins make the score go up. Upgrades make the player stronger: hp gives more hearts, speed makes you faster, power hits harder. Hide them in places worth exploring.

## Balance

If a game is too hard, players give up. Too easy, and they get bored. Watch the reviews on KITE-Net: the players will tell you!

## Changing the rules

Your code can change the kit. on_level_start runs at the start of each level.

```python
def on_level_start(n):
    print("Level", n + 1)
```

enemy_think lets you write your own enemy brain. Look at Dungeon Dash for an example!
