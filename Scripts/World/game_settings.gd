extends Node

## Remembers what was picked in the main menu, so the game scene can use it.
## This is an autoload: any script can use it as GameSettings.

var difficulty := "normal"
var path_count := 2 # how many enemy paths (spawn points) the map has
