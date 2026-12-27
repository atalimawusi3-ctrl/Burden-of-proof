extends Node
## Stand-in for the city in tests: only the site signals the case manager listens to.

signal site_entered(site_id: String)
signal site_exited(site_id: String)
