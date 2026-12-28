// want: hangs

package main

import (
	"os"
	"os/signal"
	"syscall"
)

func main() {
	c := make(chan os.Signal, 1)
	signal.Notify(c, syscall.SIGHUP, syscall.SIGTERM)
	for {
		switch <-c {
		case syscall.SIGTERM:
			break
		}
	}
}
