package states;

#if VIDEO_ALLOWED
import backend.Controls;
import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxSubState;
import flixel.util.FlxColor;
import hxvlc.flixel.FlxVideoSprite;

class VideoSubState extends FlxSubState {
	var source:Dynamic;
	var video:FlxVideoSprite;
	var cam:FlxCamera;
	var age:Float = 0;
	var done:Bool = false;

	public function new(source:Dynamic) {
		super();
		this.source = source;
	}

	override function create():Void {
		super.create();
		cam = new FlxCamera();
		cam.bgColor = FlxColor.BLACK;
		FlxG.cameras.add(cam, false);
		video = new FlxVideoSprite();
		video.cameras = [cam];
		video.bitmap.onVideoFormatSetup.add(function() {
			video.setGraphicSize(FlxG.width, FlxG.height);
			video.updateHitbox();
			video.screenCenter();
		});
		video.bitmap.onEndReached.add(function() done = true);
		video.bitmap.onEncounteredError.add(function(e:String) done = true);
		add(video);
		if (video.load(source))
			video.play();
		else
			done = true;
	}

	override function update(elapsed:Float):Void {
		Controls.update();
		super.update(elapsed);
		age += elapsed;
		if (done || (age > 0.5 && (Controls.accept || Controls.tap || Controls.back)))
			close();
	}

	override function destroy():Void {
		if (cam != null) {
			FlxG.cameras.remove(cam, true);
			cam = null;
		}
		super.destroy();
	}
}
#end
