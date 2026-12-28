// want: exits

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
		switch s {
		case syscall.SIGINT, syscall.SIGTERM:
			return
		}
	}
}
