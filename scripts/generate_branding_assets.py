#!/usr/bin/env python3
"""
SpinBite Branding Asset Generator
Generates high-resolution vector-like raster icons and logos for iOS, Android, macOS, and Flutter.
"""

import math
import os
from PIL import Image, ImageDraw, ImageFilter

CANVAS_SIZE = 2048  # 2x supersampled from 1024 for pristine antialiasing

def create_base_canvas():
    return Image.new("RGBA", (CANVAS_SIZE, CANVAS_SIZE), (0, 0, 0, 0))

def draw_squircle_background(img):
    """Draws a smooth rich gradient squircle background for launcher icons."""
    draw = ImageDraw.Draw(img)
    # Background gradient
    c1 = (225, 29, 72)    # #E11D48
    c2 = (159, 18, 57)    # #9F1239
    
    # Create gradient image
    gradient = Image.new("RGBA", (CANVAS_SIZE, CANVAS_SIZE))
    g_draw = ImageDraw.Draw(gradient)
    for y in range(CANVAS_SIZE):
        factor = y / float(CANVAS_SIZE)
        r = int(c1[0] * (1 - factor) + c2[0] * factor)
        g = int(c1[1] * (1 - factor) + c2[1] * factor)
        b = int(c1[2] * (1 - factor) + c2[2] * factor)
        g_draw.line([(0, y), (CANVAS_SIZE, y)], fill=(r, g, b, 255))
    
    # Mask to rounded rect
    mask = Image.new("L", (CANVAS_SIZE, CANVAS_SIZE), 0)
    m_draw = ImageDraw.Draw(mask)
    radius = int(CANVAS_SIZE * 0.22)
    m_draw.rounded_rectangle([(0, 0), (CANVAS_SIZE, CANVAS_SIZE)], radius=radius, fill=255)
    
    img.paste(gradient, (0, 0), mask)

def draw_circle_background(img):
    """Draws full circular gradient background."""
    gradient = Image.new("RGBA", (CANVAS_SIZE, CANVAS_SIZE))
    g_draw = ImageDraw.Draw(gradient)
    c1 = (225, 29, 72)
    c2 = (159, 18, 57)
    for y in range(CANVAS_SIZE):
        factor = y / float(CANVAS_SIZE)
        r = int(c1[0] * (1 - factor) + c2[0] * factor)
        g = int(c1[1] * (1 - factor) + c2[1] * factor)
        b = int(c1[2] * (1 - factor) + c2[2] * factor)
        g_draw.line([(0, y), (CANVAS_SIZE, y)], fill=(r, g, b, 255))
    
    mask = Image.new("L", (CANVAS_SIZE, CANVAS_SIZE), 0)
    m_draw = ImageDraw.Draw(mask)
    m_draw.ellipse([(0, 0), (CANVAS_SIZE, CANVAS_SIZE)], fill=255)
    img.paste(gradient, (0, 0), mask)

def draw_spinbite_mark(img, center=(1024, 1024), outer_radius=680, with_shadow=True):
    """
    Renders the SpinBite Wheel + Bite + Pointer mark.
    """
    cx, cy = center
    
    # 1. Subtle drop shadow
    if with_shadow:
        shadow = Image.new("RGBA", (CANVAS_SIZE, CANVAS_SIZE), (0, 0, 0, 0))
        s_draw = ImageDraw.Draw(shadow)
        s_draw.ellipse([
            (cx - outer_radius, cy - outer_radius + 40),
            (cx + outer_radius, cy + outer_radius + 40)
        ], fill=(0, 0, 0, 90))
        shadow = shadow.filter(ImageFilter.GaussianBlur(radius=50))
        img.paste(shadow, (0, 0), shadow)

    # 2. Wheel Layer
    wheel_layer = Image.new("RGBA", (CANVAS_SIZE, CANVAS_SIZE), (0, 0, 0, 0))
    w_draw = ImageDraw.Draw(wheel_layer)
    
    # Outer golden/white rim
    rim_width = 36
    w_draw.ellipse([
        (cx - outer_radius, cy - outer_radius),
        (cx + outer_radius, cy + outer_radius)
    ], fill=(255, 255, 255, 240), outline=(251, 191, 36, 255), width=rim_width)

    # Slices
    inner_radius = outer_radius - rim_width
    num_slices = 8
    slice_colors = [
        (254, 205, 211, 255),  # Soft Rose #FECDD3
        (255, 241, 242, 255),  # Cream #FFF1F2
        (251, 191, 36, 255),   # Golden Amber #FBBF24
        (254, 205, 211, 255),  # Soft Rose
        (255, 255, 255, 255),  # Crisp White
        (251, 191, 36, 255),   # Golden Amber
        (254, 205, 211, 255),  # Soft Rose
        (255, 241, 242, 255),  # Cream
    ]

    for i in range(num_slices):
        start_angle = (i * 360 / num_slices) - 90
        end_angle = ((i + 1) * 360 / num_slices) - 90
        w_draw.pieslice([
            (cx - inner_radius, cy - inner_radius),
            (cx + inner_radius, cy + inner_radius)
        ], start=start_angle, end=end_angle, fill=slice_colors[i], outline=(225, 29, 72, 180), width=12)

    # 3. Center Hub
    hub_radius = int(inner_radius * 0.32)
    w_draw.ellipse([
        (cx - hub_radius, cy - hub_radius),
        (cx + hub_radius, cy + hub_radius)
    ], fill=(225, 29, 72, 255), outline=(255, 255, 255, 255), width=24)
    
    # Hub center gold dot
    dot_radius = int(hub_radius * 0.45)
    w_draw.ellipse([
        (cx - dot_radius, cy - dot_radius),
        (cx + dot_radius, cy + dot_radius)
    ], fill=(251, 191, 36, 255))

    # 4. Pointer at top (12 o'clock)
    pointer_pts = [
        (cx, cy - outer_radius - 80),             # Tip pointing inward
        (cx - 65, cy - outer_radius + 40),        # Left shoulder
        (cx + 65, cy - outer_radius + 40),        # Right shoulder
    ]
    w_draw.polygon(pointer_pts, fill=(251, 191, 36, 255), outline=(255, 255, 255, 255))
    w_draw.line(pointer_pts + [pointer_pts[0]], fill=(180, 83, 9, 255), width=8)

    # 5. Iconic "Bite" Cutout (Upper-right sector of the wheel)
    # We cut out semicircular bites with tooth scallops
    bite_mask = Image.new("L", (CANVAS_SIZE, CANVAS_SIZE), 255)
    b_draw = ImageDraw.Draw(bite_mask)
    
    # Large bite arc at angle ~40 degrees
    bite_angle = math.radians(38)
    bx = cx + (outer_radius - 60) * math.cos(bite_angle)
    by = cy - (outer_radius - 60) * math.sin(bite_angle)
    
    # 3 scalloped teeth marks
    teeth_offsets = [-75, 0, 75]
    for toff in teeth_offsets:
        tx = bx + toff * math.sin(bite_angle)
        ty = by + toff * math.cos(bite_angle)
        b_draw.ellipse([(tx - 110, ty - 110), (tx + 110, ty + 110)], fill=0)

    # Apply bite mask to wheel layer
    wheel_layer.putalpha(ImageMath_eval_alpha(wheel_layer.getchannel('A'), bite_mask))

    # Paste wheel layer
    img.paste(wheel_layer, (0, 0), wheel_layer)

def ImageMath_eval_alpha(original_a, mask):
    """Combines original alpha and bite mask."""
    result = Image.new("L", original_a.size)
    orig_bytes = original_a.tobytes()
    mask_bytes = mask.tobytes()
    out = bytearray(len(orig_bytes))
    for i in range(len(orig_bytes)):
        out[i] = int((orig_bytes[i] * mask_bytes[i]) / 255)
    result.frombytes(bytes(out))
    return result

def generate_all_assets():
    os.makedirs("app/assets/images", exist_ok=True)
    
    print("1. Generating Master 1024x1024 Brand Icons...")
    # Master App Icon (iOS, Android Legacy, macOS)
    icon_master = create_base_canvas()
    draw_squircle_background(icon_master)
    draw_spinbite_mark(icon_master, center=(1024, 1024), outer_radius=640)
    icon_1024 = icon_master.resize((1024, 1024), Image.Resampling.LANCZOS)
    
    # Master Circular Icon (Android Round)
    round_master = create_base_canvas()
    draw_circle_background(round_master)
    draw_spinbite_mark(round_master, center=(1024, 1024), outer_radius=640)
    round_1024 = round_master.resize((1024, 1024), Image.Resampling.LANCZOS)

    # Master Transparent Mark (In-app, Splash, Foreground)
    mark_master = create_base_canvas()
    draw_spinbite_mark(mark_master, center=(1024, 1024), outer_radius=680, with_shadow=False)
    mark_1024 = mark_master.resize((1024, 1024), Image.Resampling.LANCZOS)

    # Master Adaptive Foreground (Android adaptive requires content centered in 66% zone)
    fg_master = create_base_canvas()
    draw_spinbite_mark(fg_master, center=(1024, 1024), outer_radius=500, with_shadow=True)
    fg_1024 = fg_master.resize((1024, 1024), Image.Resampling.LANCZOS)

    # Save In-App Assets
    print("2. Saving In-App Assets...")
    icon_1024.resize((512, 512), Image.Resampling.LANCZOS).save("app/assets/images/spinbite_icon.png")
    mark_1024.resize((256, 256), Image.Resampling.LANCZOS).save("app/assets/images/spinbite_mark.png")
    mark_1024.resize((128, 128), Image.Resampling.LANCZOS).save("app/assets/images/spinbite_mark_sm.png")

    # Save iOS AppIcon.appiconset
    print("3. Saving iOS AppIcon.appiconset...")
    ios_dir = "app/ios/Runner/Assets.xcassets/AppIcon.appiconset"
    ios_sizes = {
        "Icon-App-1024x1024@1x.png": 1024,
        "Icon-App-83.5x83.5@2x.png": 167,
        "Icon-App-76x76@2x.png": 152,
        "Icon-App-76x76@1x.png": 76,
        "Icon-App-60x60@3x.png": 180,
        "Icon-App-60x60@2x.png": 120,
        "Icon-App-40x40@3x.png": 120,
        "Icon-App-40x40@2x.png": 80,
        "Icon-App-40x40@1x.png": 40,
        "Icon-App-29x29@3x.png": 87,
        "Icon-App-29x29@2x.png": 58,
        "Icon-App-29x29@1x.png": 29,
        "Icon-App-20x20@3x.png": 60,
        "Icon-App-20x20@2x.png": 40,
        "Icon-App-20x20@1x.png": 20,
    }
    for filename, sz in ios_sizes.items():
        icon_1024.resize((sz, sz), Image.Resampling.LANCZOS).save(os.path.join(ios_dir, filename))

    # Save iOS LaunchImage.imageset
    print("4. Saving iOS LaunchImage.imageset...")
    launch_dir = "app/ios/Runner/Assets.xcassets/LaunchImage.imageset"
    mark_1024.resize((200, 200), Image.Resampling.LANCZOS).save(os.path.join(launch_dir, "LaunchImage.png"))
    mark_1024.resize((400, 400), Image.Resampling.LANCZOS).save(os.path.join(launch_dir, "LaunchImage@2x.png"))
    mark_1024.resize((600, 600), Image.Resampling.LANCZOS).save(os.path.join(launch_dir, "LaunchImage@3x.png"))

    # Save Android Mipmaps
    print("5. Saving Android Mipmaps...")
    android_res = "app/android/app/src/main/res"
    densities = {
        "mipmap-mdpi": (48, 108),
        "mipmap-hdpi": (72, 162),
        "mipmap-xhdpi": (96, 216),
        "mipmap-xxhdpi": (144, 324),
        "mipmap-xxxhdpi": (192, 432),
    }
    for folder, (std_sz, fg_sz) in densities.items():
        dir_path = os.path.join(android_res, folder)
        os.makedirs(dir_path, exist_ok=True)
        # Standard icon
        icon_1024.resize((std_sz, std_sz), Image.Resampling.LANCZOS).save(os.path.join(dir_path, "ic_launcher.png"))
        # Round icon
        round_1024.resize((std_sz, std_sz), Image.Resampling.LANCZOS).save(os.path.join(dir_path, "ic_launcher_round.png"))
        # Adaptive foreground
        fg_1024.resize((fg_sz, fg_sz), Image.Resampling.LANCZOS).save(os.path.join(dir_path, "ic_launcher_foreground.png"))

    # Android Splash Launch Image
    drawable_dir = os.path.join(android_res, "drawable")
    os.makedirs(drawable_dir, exist_ok=True)
    mark_1024.resize((320, 320), Image.Resampling.LANCZOS).save(os.path.join(drawable_dir, "launch_image.png"))

    # Save macOS AppIcon.appiconset
    print("6. Saving macOS AppIcon.appiconset...")
    macos_dir = "app/macos/Runner/Assets.xcassets/AppIcon.appiconset"
    macos_sizes = {
        "app_icon_16.png": 16,
        "app_icon_32.png": 32,
        "app_icon_64.png": 64,
        "app_icon_128.png": 128,
        "app_icon_256.png": 256,
        "app_icon_512.png": 512,
        "app_icon_1024.png": 1024,
    }
    for filename, sz in macos_sizes.items():
        icon_1024.resize((sz, sz), Image.Resampling.LANCZOS).save(os.path.join(macos_dir, filename))

    print("Brand Asset Generation Complete!")

if __name__ == "__main__":
    generate_all_assets()
