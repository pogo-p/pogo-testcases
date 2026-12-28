// want: hangs

package main

import (
	"os"
	"os/signal"
	"syscall"
)

type t0 struct{ ch chan struct{} }
type t1 struct{ in t0 }
type t2 struct{ in t1 }
type t3 struct{ in t2 }
type t4 struct{ in t3 }
type t5 struct{ in t4 }
type t6 struct{ in t5 }
type t7 struct{ in t6 }
type t8 struct{ in t7 }
type t9 struct{ in t8 }
type t10 struct{ in t9 }
type t11 struct{ in t10 }
type t12 struct{ in t11 }

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	done := make(chan struct{})
	close(done)
	var a t12
	b := &t12{}
	b.in.in.in.in.in.in.in.in.in.in.in.in.ch = done
	*b = a // nil again
	<-sig
	<-b.in.in.in.in.in.in.in.in.in.in.in.in.ch
}
