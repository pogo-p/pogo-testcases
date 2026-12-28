// want: exits

package main

import (
	"errors"
	"os"
	"os/signal"
	"syscall"
)

var errStop = errors.New("stop")

func try(f func()) (err error) {
	defer func() {
		switch r := recover().(type) {
		case nil:
		case error:
			err = r
		default:
			select {}
		}
	}()
	f()
	return nil
}

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	<-sig
	if try(func() {}) != nil || try(func() { panic(errStop) }) != errStop {
		select {}
	}
}
