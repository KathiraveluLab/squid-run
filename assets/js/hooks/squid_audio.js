export const SquidAudio = {
  mounted() {
    this.lastToken = -1
    this.loopTimer = null
    this.muted = true

    this.handleEvent("squid_audio", ({ token, action, text }) => {
      if (typeof token === "number" && token < this.lastToken) {
        return
      }

      if (typeof token === "number") {
        this.lastToken = token
      }

      this.stopAudio()

      if (action === "mute" || !text) {
        this.muted = true
        return
      }

      if (action === "play_loop") {
        this.muted = false
        this.speakLoop(this.lastToken, text)
      }
    })
  },

  speakLoop(expectedToken, phrase) {
    if (this.muted || this.lastToken !== expectedToken) {
      return
    }

    if (typeof window === "undefined" || !("speechSynthesis" in window)) {
      return
    }

    const synth = window.speechSynthesis
    const utterance = new SpeechSynthesisUtterance(phrase)
    utterance.rate = 1.05
    utterance.pitch = 1.2

    utterance.onend = () => {
      if (this.muted || this.lastToken !== expectedToken) {
        return
      }

      this.loopTimer = window.setTimeout(() => {
        this.speakLoop(expectedToken, phrase)
      }, 350)
    }

    utterance.onerror = () => {
      // Ignore cancellation or interruption errors triggered by rapid state changes
    }

    try {
      synth.speak(utterance)
    } catch (_err) {
      // Keep UI responsive if browser blocks speech synthesis prior to gesture
    }
  },

  stopAudio() {
    if (this.loopTimer !== null) {
      window.clearTimeout(this.loopTimer)
      this.loopTimer = null
    }

    if (typeof window !== "undefined" && "speechSynthesis" in window) {
      try {
        window.speechSynthesis.cancel()
      } catch (_err) {
        // Ignore browser speech cancel edge cases
      }
    }
  },

  destroyed() {
    this.muted = true
    this.stopAudio()
  }
}
