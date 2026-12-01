class ProximityGestureTest < Picotest::Test
  RATE = 200           # 5 ms a reading
  NONE = 50000         # what a TSD reports when nothing is in range

  def setup
    @g = ProximityGesture.new(rate: RATE, near: 50, far: 400)
    @events = []
  end

  def test_nothing_there_is_no_event
    feed(nil, 400)
    feed(NONE, 400)
    feed(900, 400)
    assert_equal [], @events
    assert_equal false, @g.present?
    assert_nil @g.level
  end

  def test_swipe
    feed(NONE, 20)
    feed(200, 20)        # 100 ms
    feed(NONE, 20)
    assert_equal [:swipe], @events
    assert_equal false, @g.present?
  end

  def test_swipe_event_comes_after_the_debounce
    feed(200, 20)
    assert_equal [], @events
    feed(NONE, 5)        # 25 ms gone: not believed yet
    assert_equal [], @events
    feed(NONE, 1)        # 30 ms
    assert_equal [:swipe], @events
  end

  def test_hold_then_release
    feed(200, 119)       # 595 ms
    assert_equal [], @events
    feed(200, 1)         # 600 ms
    assert_equal [:hold], @events
    assert_equal true, @g.holding?
    feed(200, 200)
    assert_equal [:hold], @events
    feed(NONE, 10)
    assert_equal [:hold, :release], @events
    assert_equal false, @g.holding?
  end

  def test_visit_between_swipe_and_hold_is_nothing
    feed(200, 90)        # 450 ms: too long for a swipe, too short to hold
    feed(NONE, 10)
    assert_equal [], @events
  end

  def test_push_and_pull_in_steps
    feed(300, 120)
    assert_equal [:hold], @events
    ramp(300, 170, 60)   # 130 mm closer: three 40 mm steps
    feed(170, 20)
    assert_equal [:hold, :push, :push, :push], @events
    ramp(170, 265, 60)   # 85 mm back from an anchor at 180: two steps
    feed(265, 20)
    assert_equal [:hold, :push, :push, :push, :pull, :pull], @events
  end

  def test_no_push_before_hold
    feed(300, 20)
    ramp(300, 100, 40)   # moving in, but only 300 ms in the zone
    assert_equal [], @events
  end

  def test_noise_does_not_step
    feed(300, 120)
    300.times { |i| @events << @g.update(300 + (i * 7 % 21) - 10) }
    @events.compact!
    assert_equal [:hold], @events
  end

  def test_short_dropout_does_not_end_a_hold
    feed(200, 120)
    feed(NONE, 3)        # 15 ms of lost readings
    feed(200, 50)
    assert_equal [:hold], @events
    assert_equal true, @g.present?
  end

  def test_single_stray_reading_is_not_a_visit
    feed(NONE, 10)
    feed(200, 3)         # 15 ms
    feed(NONE, 50)
    assert_equal [], @events
  end

  def test_level_and_distance
    feed(400, 10)
    assert_equal 0, @g.level
    feed(50, 40)
    assert_equal 50, @g.distance
    assert_equal 100, @g.level
    feed(225, 40)
    assert_equal 50, @g.level
  end

  def test_rate_scales_the_timing
    g = ProximityGesture.new(rate: 50, near: 50, far: 400)
    ev = []
    29.times { ev << g.update(200) }     # 580 ms at 20 ms a reading
    assert_equal [], ev.compact
    ev << g.update(200)                  # 600 ms
    assert_equal [:hold], ev.compact
  end

  def test_reset
    feed(200, 120)
    @g.reset
    assert_equal false, @g.present?
    assert_equal false, @g.holding?
  end

  def test_rejects_bad_arguments
    assert_raise(ArgumentError) { ProximityGesture.new(rate: 0, near: 50, far: 400) }
    assert_raise(ArgumentError) { ProximityGesture.new(rate: 200, near: 400, far: 50) }
    assert_raise(ArgumentError) { ProximityGesture.new(rate: 200, near: 50, far: 400, step: 0) }
    assert_raise(ArgumentError) { ProximityGesture.new(rate: 200, near: 50, far: 400, swipe_ms: 700) }
  end

  private

  def feed(d, n)
    n.times do
      e = @g.update(d)
      @events << e if e
    end
  end

  def ramp(from, to, n)
    n.times do |i|
      e = @g.update(from + (to - from) * (i + 1) / n)
      @events << e if e
    end
  end
end
