## General idea

```
sequence: |0,1,2,3,4,5|, |0|, |2,1|, |4,3,2|, |0,5,4,3|, | 1, 2, 0, 5, 4|
sequence_index:           0    1,2    3,4,5    6,7,8,9    10,11,12,13,14
read_index:               0    2,1    4,3,2    6,5,4,3     8, 7, 6, 5, 4
pattern_index:            0      1        2          3                 4
pattern_offset:           0    1,0    2,1,0    3,2,1,0     4, 3, 2, 1, 0
```

We need to figure out howto compute the read index `r` of a given sequence index `i`.

- If the read index is within the seed pattern, we can simply read `seed[r]`.
- If the read index is outside the seed pattern, we can jump to `i = r - seed.len` and repeat this process.

### Pattern offset

So given a sequence index `i`, can I figure out the pattern index?

Pattern index <- index
- `0 <- 0`
- `1 <- 1,2`
- `2 <- 3,4,5`
- `3 <- 6,7,8,9`
- `4 <- 10,11,12,13,14`
- etc.

We can say that the size of each pattern is (where `x` is the pattern index):

```python
size[x] = x + 1
```

So given a pattern index `x`, we can do the following to find the start index `i`:

```python
i = 0
for n in range(1, x + 1):
    i += n + 1
```

This is just the summation of the first `x` natural numbers! We know the formula for this summation, it is:

```python
i = x * (x + 1) / 2
```

Plugging in some test numbers to the formula, we can see that it works out:

- `x = 0: 0`
- `x = 1: 1`
- `x = 2: 3`
- `x = 3: 6`
- `x = 4: 10`

Seems like this formula takes in a pattern index `x` and gives the index `i` at the start of the pattern. So if we solve for `x`:

```python
i = x * (x + 1) / 2

2i = x * (x + 1)

x^2 + x - 2i = 0

x = (-1 +- sqrt(1 + 8i)) / 2
```

Since we know `x` will always be positive, we can get rid of `-` case.

```python
x = sqrt(1 + 8 * i) / 2 - 1 / 2
```

If we simply `floor` the results, this will allow us to fidn the pattern index `x` given a sequence index `i`!

Now if we can figure out the pattern offset `o`, then we can compute the read index `r` by:

```python
read_index = pattern_index + pattern_offset
```

### Pattern offset

Now that we know the pattern index `x` given sequence index `i`, we just need to figure out where within the
pattern `i` is. We can do this by using the original formula for `i` given `x` (below)
and storing the output in `i_start`:

```python
i_start = x * (x + 1) / 2
```

And if we simply subtract `i_start` from `i`, we should get the pattern offset:

```python
pattern_offset = i - i_start
```

Which means we have everything we need to compute the value of any sequence position `i`!
