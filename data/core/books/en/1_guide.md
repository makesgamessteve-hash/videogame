# KITE-16 User Guide

My dear grandchild, this computer is yours now. I built games on it for many years. These books will teach you everything I know. Start here!

## Switching it on

Sit down at the desk and press the use key. The KITE-16 greets you with its desktop. Each picture is a program:

- Carts: all your game cartridges
- Code: write the program of a cart
- Art and Anim: draw sprites
- Level: build the rooms
- Sound and Music: make noise!
- Library: borrow from my collection
- Run: play the cart

## Your first cart

Open Carts and pick Pixel Garden (Blocks). You see its blocks. Change a number, then press Run. Play a little, then press Esc to come back. That is how all game making works: change, run, look, repeat.

## The screen

A cart draws on a screen that is 240 dots wide and 135 dots high. The top left corner is x = 0, y = 0. Colours are numbers from 0 to 31.

```python
cls(1)
rectfill(10, 10, 50, 30, 8)
text("HELLO", 14, 20, 7)
```

## Saving

Press Save (or Ctrl+S). Samples are copied to a cart called my_ and the name, so you can never break the originals. Experiment as much as you like!

## When something breaks

Every programmer makes mistakes all day long. That is normal! The KITE-16 marks the line in red and tells you what went wrong. Read the message, fix the line, run again.
