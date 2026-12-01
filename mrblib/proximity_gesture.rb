# Gestures from one distance reading at a time.
#
# A single-point range sensor cannot see a hand move sideways, only that
# something is in front of it and how far. That is still enough for a small
# vocabulary:
#
#   :swipe    something passed through the zone and was gone again quickly
#   :hold     something came and stayed
#   :push     after a hold, it moved one step closer
#   :pull     after a hold, it moved one step away
#   :release  it left after a hold
#
# Feed #update once per sensor reading; it returns one of those symbols, or
# nil for the readings -- nearly all of them -- on which nothing happened.
#
# Time is counted in readings, not read from a clock, so the sensor's rate
# has to be given and the readings have to arrive at it. Arithmetic is
# Integer throughout: at 200 readings a second a Float per step would be
# 200 objects a second for the GC on a 32-bit build.
#
# Works with any sensor that yields a distance: ToF, ultrasonic, IR.
class ProximityGesture
  attr_reader :near, :far, :step

  # rate         readings per second
  # near, far    the zone that counts as "a hand is there", sensor units
  # swipe_ms     a visit no longer than this is a :swipe
  # hold_ms      a visit this long becomes a :hold
  # step         movement, in sensor units, per :push or :pull
  # debounce_ms  how long a change of presence must last to be believed
  def initialize(rate:, near:, far:, swipe_ms: 300, hold_ms: 600, step: 40, debounce_ms: 30)
    raise ArgumentError, "rate must be positive" unless rate > 0
    raise ArgumentError, "near must be below far" unless near < far
    raise ArgumentError, "step must be positive" unless step > 0
    raise ArgumentError, "swipe_ms must be below hold_ms" unless swipe_ms < hold_ms
    @near = near
    @far = far
    @step = step
    @swipe_n = samples(swipe_ms, rate)
    @hold_n = samples(hold_ms, rate)
    @debounce_n = samples(debounce_ms, rate)
    reset
  end

  def reset
    @present = false
    @held = false
    @in_run = 0        # consecutive readings inside the zone
    @out_run = 0       # consecutive readings outside it
    @duration = 0      # readings since the hand arrived
    @distance = 0      # smoothed distance while present
    @anchor = 0        # where the next push/pull is measured from
    self
  end

  # Something is in the zone (and has been for debounce_ms).
  def present?
    @present
  end

  # A :hold has fired and the hand has not left yet.
  def holding?
    @held
  end

  # Smoothed distance of the hand, or nil when nothing is there.
  def distance
    @present ? @distance : nil
  end

  # Where the hand is across the zone: 0 at far, 100 at near. nil when
  # nothing is there. A slider, for when steps are too coarse.
  def level
    return nil unless @present
    (@far - @distance) * 100 / (@far - @near)
  end

  # One reading: a distance, or nil when the sensor saw nothing (pass nil
  # for out-of-range markers such as TSD::OUT_OF_RANGE -- or leave them, a
  # value beyond far counts as nothing too).
  def update(d)
    if d && d >= @near && d <= @far
      @in_run += 1
      @out_run = 0
      inside = true
    else
      @out_run += 1
      @in_run = 0
      inside = false
    end

    unless @present
      if @in_run >= @debounce_n
        @present = true
        @held = false
        @duration = @in_run
        @distance = d
      end
      return nil
    end

    @duration += 1

    unless inside
      return nil if @out_run < @debounce_n
      # Gone. The visit ended when the readings stopped, debounce_ms ago.
      visit = @duration - @out_run
      was_held = @held
      @present = false
      @held = false
      return :release if was_held
      return visit <= @swipe_n ? :swipe : nil
    end

    # Halfway to the new reading: one stray value moves it half as far.
    # Integer division rounds down, so approaching a steady reading from
    # below it settles one unit short. Against a step of tens, ignored.
    dist = (@distance + d) / 2
    @distance = dist

    unless @held
      if @duration >= @hold_n
        @held = true
        @anchor = dist
        return :hold
      end
      return nil
    end

    # One event per step moved and one per reading, so a long movement
    # comes out as a run of events over the following readings.
    anchor = @anchor
    step = @step
    if dist <= anchor - step
      @anchor = anchor - step
      return :push
    end
    if dist >= anchor + step
      @anchor = anchor + step
      return :pull
    end
    nil
  end

  private

  # Milliseconds to readings, rounded up, at least one.
  def samples(ms, rate)
    n = (ms * rate + 999) / 1000
    n < 1 ? 1 : n
  end
end
