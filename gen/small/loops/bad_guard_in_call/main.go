// want: hangs

package main

import (
	"os"
	"os/signal"
	"syscall"
	"time"
)

var on bool

func gone(p string) bool {
	_, err := os.Stat(p)
	return err != nil
}

func here(p string) error {
	if on {
		if gone(p) {
			return os.ErrNotExist
		}
	}
	return nil
}

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	<-sig
	for here("/a") == nil { // for ever
		time.Sleep(time.Millisecond)
	}
}
