# avo-collaboration registers a Zeitwerk on_load callback from inside an
# ActiveRecord on_load hook. If ActiveRecord::Base is first loaded during
# eager loading, Zeitwerk already holds its mutex and boot fails with
# "deadlock; recursive locking (ThreadError)". Loading it here, before
# eager loading starts, runs that hook outside the lock.
ActiveRecord::Base if defined?(Avo::Collaboration)
