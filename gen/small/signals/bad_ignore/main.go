// want: hangs

package main

import (
	"os/signal"
	"syscall"
	"time"
)

func main() {
	signal.Ignore(syscall.SIGTERM)
	select {
	case <-time.After(time.Hour):
	}
}
