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

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	<-sig
	for {
		x := false
		if on { // never
			if _, err := os.Stat("/a"); err != nil {
				x = true
				os.Remove("/c")
			} else {
				x = true
				os.Remove("/d")
			}
		}
		if x {
			return
		}
		time.Sleep(time.Millisecond)
	}
}
