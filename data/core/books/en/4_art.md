# Pixels, Voxels and Animation

A game needs pictures! The KITE-16 draws with sprites: small pictures of 16 by 16 dots.

## The Art app

Open a cart and choose Art. The big square is the sprite you paint. On the right is the whole sprite sheet. Click a cell there to pick a sprite.

- pen paints one dot
- fill pours colour into an area
- erase makes dots see-through
- pick takes a colour from the sprite

## Good pixel art

Start with a dark outline. Use few colours. Give your hero big eyes so we can see where she looks. Make enemies look different from friends!

## Animation

Open Anim. An animation is a list of sprite numbers and a speed. Press new, then add frames. Two frames that are a little different already look alive.

## Using sprites in code

spr draws sprite number n at x, y.

```python
def draw():
    cls(3)
    spr(8, 100, 60)
```

## Voxels

Voxels are 3D pixels, like tiny building blocks. The Library has voxel models: trees, chests, crystals. One day, when you step inside your games, you will see them all around you...
