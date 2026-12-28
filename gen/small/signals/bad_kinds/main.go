// want: hangs

package main

import (
	"os"
	"os/signal"
	"syscall"
)

func main() {
	c := make(chan os.Signal, 1)
	signal.Notify(c, os.Interrupt, syscall.SIGTERM)
	for s := range c {
		if s == os.Interrupt {
			return
		}
	}
}
