# Differences from zstd-go

## API

Differences from Go's API, besides the idiomatic shapes: `decode_to_slice` is Go's "dst with room"
(a frame with a content size needs `dst` to hold it, one without needs room for the block it is
decoding, up to 128 KiB, else `Error::OutputLimit`). The czi decoder decodes straight into `dst` when the content
size fits, as Go does (hi/lo frames go through a scratch buffer that is kept between calls).

## Decoding rules

A frame with a content size decodes exactly as libzstd's one-shot `ZSTD_decompress` does, which is
what libCZI calls; one without follows `ZSTD_decompressStream` (window at most 2^27 + 1). The
decode rules are zstd-go's. Skippable frames decode
to nothing.

## Threads

zstd-go decodes the frames of an input one after another and uses no goroutines. This crate
decodes the frames of an input of several frames on up to `Limits::max_threads` threads when
their output fits the buffer without growing ([threading.md](threading.md)). The output, the
error (the one of the first frame that fails) and the `max_alloc` charges of the output buffer
are the serial loop's for every thread count; `max_threads = 1` is that loop alone.

## Growth of the output

Two cases where zstd-go fails and this crate decodes:

- Go cuts each growth of the output to the end of the frame, so an input of many frames charges
  its memory limit (and copies) a sum that grows with the square of the number of frames. Here the
  buffer at least doubles for a frame after the first one with output, or takes what is left of
  `max_alloc` ([limits.md](limits.md)). The charges of an input of one frame are Go's. Those of an
  input of several frames differ, in rare cases to more than Go's (at most about four times the
  output).
- A frame with a content size does not bound a compressed block to 128 KiB or to its window. Go
  gives such a block the room that happens to be there, so the result (corrupt input or the
  output) depends on the capacity of `dst`. Here the output grows and the block is decoded again,
  which gives what libzstd's one-shot `ZSTD_decompress` gives with a `dst` of the content size. The
  error is `AllocLimit` where that growth does not fit `max_alloc`, and `OutputLimit` in
  `decode_to_slice` where the content size does not fit `dst`. The parity inputs that show it are
  in `tests/parity/known-differences.txt`.

## Errors

One enum, `zstd::Error`, with a variant for each Go error: `Corrupt(&str)` is `ErrCorrupt` and
every error that wraps it (czi's `errHeader`, `errHiLo`, `errNoSize`, `errSizeLeft` included; the
text says which), `Checksum`, `Dictionary`, `AllocLimit` (`ErrMemoryLimit`) and `WindowTooLarge`
are the `Err*` values, `Mode` is czi's `errMode`, and `Cancelled` is `ctx.Err()`. `OutputLimit`
and `OutOfMemory` have no Go counterpart. Go's `errOverlap` (`src` inside `dst`'s spare
capacity) cannot happen here: the borrow checker rules it out. A failed decode appends nothing to
`dst` (Go returns `dst[:start]`).
