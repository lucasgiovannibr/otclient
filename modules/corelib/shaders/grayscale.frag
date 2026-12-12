// Greyscale of a widget image, keeping its alpha: the saturation -1 of the MultiEffect of the official client.
uniform sampler2D u_Tex0;
uniform vec4 u_Color;
uniform float u_Opacity;
varying vec2 v_TexCoord;

void main()
{
  vec4 color = texture2D(u_Tex0, v_TexCoord) * u_Color;
  float gray = dot(color.rgb, vec3(0.299, 0.587, 0.114));
  gl_FragColor = vec4(gray, gray, gray, color.a * u_Opacity);
}
