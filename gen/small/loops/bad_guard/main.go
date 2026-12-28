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
		if on { // never
			if _, err := os.Stat("/a"); err != nil {
				if _, err := os.Stat("/b"); err != nil {
					return
				}
			}
		}
		time.Sleep(time.Millisecond)
	}
}
