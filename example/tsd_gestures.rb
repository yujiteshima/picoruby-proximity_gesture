# Wave at a TSD20.
#
# Point the sensor up from the desk. A hand passing over it is a :swipe;
# a hand that stays is a :hold, after which lowering and raising it gives
# :push and :pull, one per 40 mm, until it leaves (:release).
#
# Needs picoruby-pono_tsd and picoruby-proximity_gesture in the build
# (wiring as in picoruby-pono_tsd's examples). Not run on a board yet.
#
# What to do with the events is yours: :swipe to skip a track, :push and
# :pull for volume, #level for a slider.

RATE = 200

tsd = TSD.open(unit: :RP2040_UART0, txd_pin: 0, rxd_pin: 1)
tsd.start_ranging

gesture = ProximityGesture.new(rate: RATE, near: 50, far: 400)

loop do
  # raw: true keeps the out-of-range frames coming, so that "nothing
  # there" still advances the gesture clock one reading at a time.
  d = tsd.read_distance(raw: true)
  event = gesture.update(d)
  next unless event

  if event == :push || event == :pull
    puts "#{event}  (#{gesture.distance} mm, level #{gesture.level})"
  else
    puts event.to_s
  end
end
