# picoruby-proximity_gesture

Hand gestures from a single distance sensor, for
[PicoRuby](https://github.com/picoruby/picoruby). Pure Ruby, `mrblib/`
only, Integer arithmetic only.

A single-point range sensor cannot see a hand move sideways — only that
something is in front of it, and how far. That is still a vocabulary:

| event | what happened |
|---|---|
| `:swipe` | something passed through and was gone again within `swipe_ms` |
| `:hold` | something came and stayed for `hold_ms` |
| `:push` | after a hold, it moved one `step` closer |
| `:pull` | after a hold, it moved one `step` away |
| `:release` | it left after a hold |

It is not tied to a sensor: anything that yields a distance works — a ToF
LiDAR, `picoruby-hcsr04`, `picoruby-vl53l0x`.

## Usage

```ruby
require 'proximity_gesture'

gesture = ProximityGesture.new(rate: 200, near: 50, far: 400)

loop do
  event = gesture.update(sensor.read)   # a distance, or nil for "nothing"
  case event
  when :swipe then next_track
  when :push  then volume_up
  when :pull  then volume_down
  end
end
```

`update` takes one reading and returns an event or, nearly always, `nil`.
A long movement comes out as a run of `:push` or `:pull`, one per reading,
so the count follows the distance moved.

Time is counted in readings, not read from a clock: say what `rate` the
sensor runs at, and call `update` once per reading — including the ones
where it saw nothing.

## API

| | |
|---|---|
| `.new(rate:, near:, far:, swipe_ms: 300, hold_ms: 600, step: 40, debounce_ms: 30)` | `near`..`far` is the zone that counts as a hand; `step` is in the sensor's units |
| `#update(distance)` | event or `nil`. `nil`, or anything outside `near`..`far`, is "nothing there" |
| `#present?` | something is in the zone |
| `#holding?` | between `:hold` and `:release` |
| `#distance` | smoothed distance of the hand, `nil` when absent |
| `#level` | 0 at `far` … 100 at `near`, `nil` when absent — a slider |
| `#reset` | forget the current visit |

## The rules, exactly

- Presence changes only after `debounce_ms` of agreeing readings, so one
  stray value neither starts nor ends a visit. Events are therefore that
  much late.
- A visit of at most `swipe_ms` is a `:swipe`; one that reaches `hold_ms`
  is a `:hold`. In between is deliberately nothing — the gap is what keeps
  a slow swipe from being read as the start of a hold.
- `:push` and `:pull` only happen after `:hold`, so the hand's arrival is
  never a push.
- The distance is smoothed by averaging each reading with the previous
  estimate. Integer division rounds down, so it settles up to one unit
  short of a steady reading.

`test/proximity_gesture_test.rb` pins each of these.

## Not measured yet

Only synthetic sequences so far: no real hand over a real sensor. The
defaults (300 / 600 ms, 40 mm steps, a 50–400 mm zone) are first guesses
for a hand over a desk and will want tuning. `example/tsd_gestures.rb` is
the loop to tune them with, on a PONO TSD20.

## Build

```ruby
conf.gem github: 'yujiteshima/picoruby-proximity_gesture', branch: 'main'
```

## Tests

```sh
ln -s "$PWD" ../picoruby/mrbgems/picoruby-proximity_gesture
cd ../picoruby && rake "test:gems:picoruby[picoruby-proximity_gesture]"
```

## License

MIT
