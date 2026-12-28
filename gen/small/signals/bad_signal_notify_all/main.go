// want: hangs, rarely

package main

import (
	"os"
	"os/signal"
	"syscall"
)

func main() {
	c := make(chan os.Signal, 1)
	signal.Notify(c)
	for s := range c {
		if s == syscall.SIGTERM {
			return
		}
	}
}
