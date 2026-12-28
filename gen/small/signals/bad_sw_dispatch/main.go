// want: hangs, rarely

package main

import (
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ch := make(chan os.Signal, 1)
	signal.Notify(ch, syscall.SIGHUP, syscall.SIGTERM)
	for s := range ch {
		switch s {
		case syscall.SIGHUP:
			continue
		case syscall.SIGTERM:
			return
		}
	}
}
