package io.github.jacknnnbauer.isle

// audio_service 需要与后台服务共用 FlutterEngine，所以继承 AudioServiceActivity。
import com.ryanheise.audioservice.AudioServiceActivity

class MainActivity : AudioServiceActivity()
